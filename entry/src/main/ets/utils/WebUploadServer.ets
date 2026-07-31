/**
 * Web 上传服务器
 * 参考 PPSSPP 的 WebServer 实现
 * 启动一个 HTTP 服务器，允许用户通过浏览器上传文件到游戏目录
 */
import { socket } from '@kit.NetworkKit';
import { wifiManager } from '@kit.ConnectivityKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import { deviceInfo } from '@kit.BasicServicesKit';
import { I18n } from './I18nManager';

const DOMAIN = 0x0000;
const TAG = 'WebUploadServer';

// 连接上下文
interface ConnectionContext {
  chunks: Uint8Array[];      // 数据块列表
  totalLength: number;       // 已接收的 body 数据总长度
  headersParsed: boolean;
  contentLength: number;
  boundary: string;
  method: string;
  path: string;
}

// 服务器状态
export enum ServerStatus {
  STOPPED = 'stopped',
  STARTING = 'starting',
  RUNNING = 'running',
  STOPPING = 'stopping'
}

// 上传进度信息
export interface UploadProgress {
  filename: string;
  uploadedBytes: number;
  totalBytes: number;
}

// 服务器信息
export interface ServerInfo {
  status: ServerStatus;
  port: number;
  localIp: string;
  uploadPath: string;
}

/**
 * Web 上传服务器管理器
 */
export class WebUploadServer {
  private static instance: WebUploadServer | null = null;
  private tcpServer: socket.TCPSocketServer | null = null;
  private status: ServerStatus = ServerStatus.STOPPED;
  private port: number = 8080;
  private localIp: string = '';
  private uploadPath: string = '';
  private uploadProgress: Map<number, UploadProgress> = new Map();
  private connectionId: number = 0;
  private statusListeners: ((info: ServerInfo) => void)[] = [];
  private connectionContexts: Map<number, ConnectionContext> = new Map();
  private uploadCompleteListeners: ((filename: string, size: number) => void)[] = [];

  private constructor() {}

  public static getInstance(): WebUploadServer {
    if (!WebUploadServer.instance) {
      WebUploadServer.instance = new WebUploadServer();
    }
    return WebUploadServer.instance;
  }

  /**
   * 启动服务器
   */
  public async start(uploadPath: string, port: number = 8080): Promise<boolean> {
    if (this.status === ServerStatus.RUNNING) {
      hilog.info(DOMAIN, TAG, 'Server already running');
      return true;
    }

    if (this.status === ServerStatus.STARTING) {
      hilog.info(DOMAIN, TAG, 'Server is starting');
      return false;
    }

    // 确保旧的服务器实例被清理
    if (this.tcpServer) {
      try {
        this.tcpServer.off('connect');
      } catch (e) {
        // ignore
      }
      this.tcpServer = null;
    }

    this.status = ServerStatus.STARTING;
    this.notifyStatusChange();
    this.uploadPath = uploadPath;

    try {
      // 获取本地 IP 地址
      this.localIp = await this.getLocalIpAddress();
      if (!this.localIp) {
        hilog.error(DOMAIN, TAG, 'Failed to get local IP address');
        this.status = ServerStatus.STOPPED;
        this.notifyStatusChange();
        return false;
      }

      // 尝试在指定端口或备用端口上启动服务器
      const portsToTry = [port, port + 1, port + 2, port + 10, port + 100];
      let started = false;

      for (const tryPort of portsToTry) {
        try {
          // 创建新的 TCP 服务器实例
          this.tcpServer = socket.constructTCPSocketServerInstance();

          // 绑定地址和端口
          const address: socket.NetAddress = {
            address: '0.0.0.0',
            port: tryPort,
            family: 1
          };

          await this.tcpServer.listen(address);
          this.port = tryPort;
          hilog.info(DOMAIN, TAG, `Server listening on ${this.localIp}:${this.port}`);
          started = true;
          break;
        } catch (err) {
          const error = err as BusinessError;
          hilog.warn(DOMAIN, TAG, `Failed to bind port ${tryPort}: ${error.message}, trying next port...`);
          // 清理失败的实例
          if (this.tcpServer) {
            try {
              this.tcpServer.off('connect');
            } catch (e) {
              // ignore
            }
            this.tcpServer = null;
          }
        }
      }

      if (!started || !this.tcpServer) {
        hilog.error(DOMAIN, TAG, 'Failed to start server on any port');
        this.status = ServerStatus.STOPPED;
        this.notifyStatusChange();
        return false;
      }

      // 监听连接事件
      const server = this.tcpServer;
      server.on('connect', (connection: socket.TCPSocketConnection) => {
        this.handleConnection(connection);
      });

      this.status = ServerStatus.RUNNING;
      this.notifyStatusChange();
      return true;
    } catch (err) {
      const error = err as BusinessError;
      hilog.error(DOMAIN, TAG, `Failed to start server: ${error.message}, code: ${error.code}`);
      this.status = ServerStatus.STOPPED;
      this.notifyStatusChange();
      return false;
    }
  }

  /**
   * 停止服务器
   * 根据鸿蒙官方文档，TCPSocketServer.close() 方法在 API 20+ 可用
   * 该方法会停止监听并释放绑定的端口
   */
  public async stop(): Promise<void> {
    if (this.status !== ServerStatus.RUNNING) {
      return;
    }

    this.status = ServerStatus.STOPPING;
    this.notifyStatusChange();

    try {
      if (this.tcpServer) {
        // 先取消事件订阅
        this.tcpServer.off('connect');
        // 关闭所有连接上下文
        this.connectionContexts.clear();
        // 调用 close() 方法停止监听并释放端口 (API 20+)
        try {
          await this.tcpServer.close();
          hilog.info(DOMAIN, TAG, 'TCPSocketServer closed successfully');
        } catch (closeErr) {
          // close() 方法可能在低版本 API 不可用，忽略错误
          hilog.warn(DOMAIN, TAG, `TCPSocketServer.close() failed (may not be supported): ${(closeErr as Error).message}`);
        }
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, `Error stopping server: ${(err as Error).message}`);
    } finally {
      // 无论如何都要释放服务器引用
      this.tcpServer = null;
    }

    this.status = ServerStatus.STOPPED;
    this.uploadProgress.clear();
    this.notifyStatusChange();
    hilog.info(DOMAIN, TAG, 'Server stopped');
  }

  /**
   * 获取服务器信息
   */
  public getServerInfo(): ServerInfo {
    return {
      status: this.status,
      port: this.port,
      localIp: this.localIp,
      uploadPath: this.uploadPath
    };
  }

  /**
   * 获取上传进度列表
   */
  public getUploadProgress(): UploadProgress[] {
    return Array.from(this.uploadProgress.values());
  }

  /**
   * 添加状态监听器
   */
  public addStatusListener(listener: (info: ServerInfo) => void): void {
    this.statusListeners.push(listener);
  }

  /**
   * 移除状态监听器
   */
  public removeStatusListener(listener: (info: ServerInfo) => void): void {
    const index = this.statusListeners.indexOf(listener);
    if (index !== -1) {
      this.statusListeners.splice(index, 1);
    }
  }

  /**
   * 添加上传完成监听器
   * 参考 PPSSPP 的 g_OSD.Show() 实现，每上传成功一个文件就通知 UI 显示 toast
   */
  public addUploadCompleteListener(listener: (filename: string, size: number) => void): void {
    this.uploadCompleteListeners.push(listener);
  }

  /**
   * 移除上传完成监听器
   */
  public removeUploadCompleteListener(listener: (filename: string, size: number) => void): void {
    const index = this.uploadCompleteListeners.indexOf(listener);
    if (index !== -1) {
      this.uploadCompleteListeners.splice(index, 1);
    }
  }

  /**
   * 通知上传完成
   */
  private notifyUploadComplete(filename: string, size: number): void {
    for (const listener of this.uploadCompleteListeners) {
      listener(filename, size);
    }
  }

  /**
   * 通知状态变化
   */
  private notifyStatusChange(): void {
    const info = this.getServerInfo();
    for (const listener of this.statusListeners) {
      listener(info);
    }
  }

  /**
   * 获取本地 IP 地址
   */
  private async getLocalIpAddress(): Promise<string> {
    try {
      const ipInfo = wifiManager.getIpInfo();
      if (ipInfo && ipInfo.ipAddress) {
        const ip = this.intToIp(ipInfo.ipAddress);
        hilog.info(DOMAIN, TAG, `Local IP: ${ip}`);
        return ip;
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, `Failed to get WiFi IP: ${(err as Error).message}`);
    }
    return '0.0.0.0';
  }

  /**
   * 将整数 IP 转换为点分十进制格式
   * wifiManager.getIpInfo() 返回大端序（网络字节序）整数
   */
  private intToIp(ipInt: number): string {
    return `${(ipInt >> 24) & 0xff}.${(ipInt >> 16) & 0xff}.${(ipInt >> 8) & 0xff}.${ipInt & 0xff}`;
  }

  /**
   * 合并数据块为单个 Uint8Array
   */
  private mergeChunks(chunks: Uint8Array[]): Uint8Array {
    if (chunks.length === 1) return chunks[0];
    const totalLength = chunks.reduce((sum, chunk) => sum + chunk.length, 0);
    const result = new Uint8Array(totalLength);
    let offset = 0;
    for (const chunk of chunks) {
      result.set(chunk, offset);
      offset += chunk.length;
    }
    return result;
  }

  /**
   * 处理客户端连接
   *
   * 关键设计（对比 PPSSPP）：
   * PPSSPP 使用 C++ 阻塞式 HTTP 库，天然支持流式读取。
   * 我们使用鸿蒙 TCPSocketServer 事件驱动模型，数据分片到达。
   *
   * 浏览器端已经做了分批（MAX_BATCH_FILES=50, MAX_BATCH_BYTES=50MB），
   * 每批是一个独立的 HTTP POST 请求。所以服务端只需要：
   * 1. 用 chunks 数组收集数据片段（避免 O(n²) 的逐次拷贝）
   * 2. 等 body 收齐后一次性合并处理
   * 3. 返回 200 让浏览器发下一批
   */
  private handleConnection(connection: socket.TCPSocketConnection): void {
    const connId = ++this.connectionId;

    const context: ConnectionContext = {
      chunks: [],
      totalLength: 0,
      headersParsed: false,
      contentLength: 0,
      boundary: '',
      method: '',
      path: ''
    };
    this.connectionContexts.set(connId, context);

    connection.on('message', (value: socket.SocketMessageInfo) => {
      const ctx = this.connectionContexts.get(connId);
      if (!ctx) return;

      const newData = new Uint8Array(value.message);

      if (!ctx.headersParsed) {
        // 在 headers 解析前，先暂存到 chunks
        ctx.chunks.push(newData);

        // 尝试解析 headers
        const buffer = this.mergeChunks(ctx.chunks);
        const headerEnd = this.findHeaderEnd(buffer);
        if (headerEnd === -1) return; // headers 不完整

        const headerStr = this.uint8ArrayToString(buffer.slice(0, headerEnd));
        const lines = headerStr.split('\r\n');
        const requestLine = lines[0];
        const parts = requestLine.split(' ');

        if (parts.length < 2) {
          this.sendErrorResponse(connection, 400, 'Bad Request');
          this.connectionContexts.delete(connId);
          return;
        }

        ctx.method = parts[0];
        ctx.path = parts[1];

        for (const line of lines) {
          const lowerLine = line.toLowerCase();
          if (lowerLine.startsWith('content-length:')) {
            ctx.contentLength = parseInt(line.substring(15).trim(), 10);
          } else if (lowerLine.startsWith('content-type:')) {
            const boundaryMatch = line.match(/boundary=([^\s;]+)/i);
            if (boundaryMatch) {
              ctx.boundary = boundaryMatch[1];
            }
          }
        }

        ctx.headersParsed = true;
        // 只保留 body 部分
        const bodyData = buffer.slice(headerEnd + 4);
        ctx.chunks = bodyData.length > 0 ? [bodyData] : [];
        ctx.totalLength = bodyData.length;

        // 处理 GET 请求（立即响应）
        if (ctx.method === 'GET') {
          if (ctx.path === '/' || ctx.path === '/upload') {
            this.sendUploadPage(connection);
          } else {
            this.sendErrorResponse(connection, 404, 'Not Found');
          }
          this.connectionContexts.delete(connId);
          return;
        }

        if (ctx.method !== 'POST' || ctx.path !== '/upload_file') {
          this.sendErrorResponse(connection, 405, 'Method Not Allowed');
          this.connectionContexts.delete(connId);
          return;
        }

        // POST 请求：检查 body 是否已收齐
        if (ctx.totalLength >= ctx.contentLength) {
          const body = this.mergeChunks(ctx.chunks);
          this.connectionContexts.delete(connId);
          this.handleFileUploadBinary(connection, connId, body.slice(0, ctx.contentLength), ctx.boundary);
        }
        return;
      }

      // headers 已解析，继续收集 body 数据
      ctx.chunks.push(newData);
      ctx.totalLength += newData.length;

      // 检查 body 是否收齐
      if (ctx.totalLength >= ctx.contentLength) {
        const body = this.mergeChunks(ctx.chunks);
        this.connectionContexts.delete(connId);
        this.handleFileUploadBinary(connection, connId, body.slice(0, ctx.contentLength), ctx.boundary);
      }
    });

    connection.on('close', () => {
      this.uploadProgress.delete(connId);
      this.connectionContexts.delete(connId);
    });
  }

  /**
   * 在二进制数据中查找 header 结束位置 (\r\n\r\n)
   */
  private findHeaderEnd(data: Uint8Array): number {
    for (let i = 0; i < data.length - 3; i++) {
      if (data[i] === 0x0d && data[i + 1] === 0x0a &&
          data[i + 2] === 0x0d && data[i + 3] === 0x0a) {
        return i;
      }
    }
    return -1;
  }

  /**
   * Uint8Array 转字符串（仅用于 ASCII/UTF-8 文本）
   */
  private uint8ArrayToString(data: Uint8Array): string {
    const decoder = new util.TextDecoder('utf-8');
    return decoder.decodeToString(data);
  }

  /**
   * 发送上传页面
   */
  private sendUploadPage(connection: socket.TCPSocketConnection): void {
    const html = this.getUploadPageHtml();
    const htmlBytes = this.stringToArrayBuffer(html);
    const headers = `HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: ${htmlBytes.byteLength}\r\nConnection: close\r\n\r\n`;
    this.sendResponseWithBody(connection, headers, htmlBytes);
  }

  /**
   * 发送错误响应
   */
  private sendErrorResponse(connection: socket.TCPSocketConnection, code: number, message: string): void {
    const body = `<html><body><h1>${code} ${message}</h1></body></html>`;
    const bodyBytes = this.stringToArrayBuffer(body);
    const headers = `HTTP/1.1 ${code} ${message}\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: ${bodyBytes.byteLength}\r\nConnection: close\r\n\r\n`;
    this.sendResponseWithBody(connection, headers, bodyBytes);
  }

  /**
   * 发送带有二进制 body 的响应
   * 先发送 headers，再发送 body，确保 UTF-8 编码正确
   */
  private sendResponseWithBody(connection: socket.TCPSocketConnection, headers: string, body: ArrayBuffer): void {
    // 先发送 headers
    const headerOptions: socket.TCPSendOptions = {
      data: headers
    };
    connection.send(headerOptions).then(() => {
      hilog.info(DOMAIN, TAG, 'Headers sent, sending body...');
      // 再发送 body
      const bodyOptions: socket.TCPSendOptions = {
        data: body
      };
      return connection.send(bodyOptions);
    }).then(() => {
      hilog.info(DOMAIN, TAG, 'Body sent successfully');
      connection.close();
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, `Failed to send response: ${err.message}`);
      try {
        connection.close();
      } catch (e) {
        // ignore
      }
    });
  }

  /**
   * 字符串转 ArrayBuffer（UTF-8 编码）
   */
  private stringToArrayBuffer(str: string): ArrayBuffer {
    const encoder = new util.TextEncoder();
    return encoder.encodeInto(str).buffer;
  }

  /**
   * 处理文件上传（二进制方式）
   * 参考 PPSSPP 的 HandleMultipartPart 实现
   *
   * 使用 async 避免同步文件 I/O 阻塞事件循环，
   * 这是大文件夹上传卡死的根本原因。
   */
  private async handleFileUploadBinary(connection: socket.TCPSocketConnection, connId: number, body: Uint8Array, boundary: string): Promise<void> {
    if (!boundary) {
      this.sendErrorResponse(connection, 400, 'Bad Request: Missing boundary');
      return;
    }

    const boundaryBytes = this.stringToUint8Array('--' + boundary);

    let offset = 0;
    let filesProcessed = 0;

    // 跳过第一个 boundary（如果存在）
    const firstBoundaryEnd = this.findSequence(body, boundaryBytes, 0);
    if (firstBoundaryEnd !== -1) {
      offset = firstBoundaryEnd + boundaryBytes.length;
      // 跳过 boundary 后的 \r\n
      if (offset + 2 <= body.length && body[offset] === 0x0d && body[offset + 1] === 0x0a) {
        offset += 2;
      }
    }

    // 预计算 contentEndMarker，避免每次循环重复创建
    const contentEndMarker = this.stringToUint8Array('\r\n--' + boundary);

    while (offset < body.length) {
      // 查找 part header 结束位置
      const partHeaderEnd = this.findHeaderEnd(body.slice(offset));
      if (partHeaderEnd === -1) {
        break;
      }

      // 解析 part headers
      const partHeaderBytes = body.slice(offset, offset + partHeaderEnd);
      const partHeader = this.uint8ArrayToString(partHeaderBytes);

      // 提取文件名
      const filenameMatch = partHeader.match(/filename="([^"]+)"/);
      if (!filenameMatch) {
        // 不是文件字段，跳过
        offset += partHeaderEnd + 4;
        // 查找下一个 boundary
        const nextBoundary = this.findSequence(body, boundaryBytes, offset);
        if (nextBoundary === -1) break;
        offset = nextBoundary + boundaryBytes.length + 2; // +2 for \r\n
        continue;
      }

      const filename = filenameMatch[1];
      offset += partHeaderEnd + 4; // 跳过 headers 和 \r\n\r\n

      // 查找文件内容结束位置（下一个 boundary 前的 \r\n）
      const contentEnd = this.findSequence(body, contentEndMarker, offset);

      if (contentEnd === -1) {
        // 没找到结束标记，可能是最后一个文件
        break;
      }

      // 提取文件内容（二进制）
      const fileContent = body.slice(offset, contentEnd);

      // 异步保存文件，避免阻塞事件循环
      await this.saveUploadedFileAsync(filename, fileContent, connId);
      filesProcessed++;

      // 移动到下一个 part
      offset = contentEnd + contentEndMarker.length;
      // 检查是否是结束 boundary (--)
      if (offset + 2 <= body.length && body[offset] === 0x2d && body[offset + 1] === 0x2d) {
        break;
      }
      // 跳过 \r\n
      if (offset + 2 <= body.length && body[offset] === 0x0d && body[offset + 1] === 0x0a) {
        offset += 2;
      }
    }

    hilog.info(DOMAIN, TAG, `Batch complete: ${filesProcessed} files processed`);

    // 发送简洁的 200 响应（参考 PPSSPP：只返回 200 text/plain）
    // 不需要发送完整 HTML 页面，浏览器 XHR 只检查 status code
    const responseBody = 'OK';
    const responseBytes = this.stringToArrayBuffer(responseBody);
    const headers = `HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: ${responseBytes.byteLength}\r\nConnection: close\r\n\r\n`;
    this.sendResponseWithBody(connection, headers, responseBytes);
  }

  /**
   * 在二进制数据中查找指定序列
   */
  private findSequence(data: Uint8Array, sequence: Uint8Array, startOffset: number): number {
    for (let i = startOffset; i <= data.length - sequence.length; i++) {
      let found = true;
      for (let j = 0; j < sequence.length; j++) {
        if (data[i + j] !== sequence[j]) {
          found = false;
          break;
        }
      }
      if (found) {
        return i;
      }
    }
    return -1;
  }

  /**
   * 字符串转 Uint8Array
   */
  private stringToUint8Array(str: string): Uint8Array {
    const encoder = new util.TextEncoder();
    return encoder.encodeInto(str);
  }

  /**
   * 异步保存上传的文件
   * 使用异步 I/O 避免阻塞事件循环，这是解决大文件夹上传卡死的关键
   */
  private async saveUploadedFileAsync(filename: string, content: Uint8Array, connId: number): Promise<void> {
    try {
      // 处理带路径的文件名（文件夹上传时会有路径）
      // 安全检查：防止路径遍历攻击，但保留目录结构
      let safePath = filename;
      // 移除开头的斜杠
      while (safePath.startsWith('/') || safePath.startsWith('\\')) {
        safePath = safePath.substring(1);
      }
      // 防止 .. 路径遍历
      safePath = safePath.replace(/\.\./g, '_');
      // 统一使用正斜杠
      safePath = safePath.replace(/\\/g, '/');

      const filePath = `${this.uploadPath}/${safePath}`;

      // 确保目录存在
      const lastSlash = filePath.lastIndexOf('/');
      if (lastSlash > 0) {
        const dirPath = filePath.substring(0, lastSlash);
        try {
          await fileIo.mkdir(dirPath, true);
        } catch (e) {
          // 目录可能已存在，忽略错误
        }
      }

      // 更新上传进度
      this.uploadProgress.set(connId, {
        filename: safePath,
        uploadedBytes: content.length,
        totalBytes: content.length
      });

      // 异步写入文件
      const file = await fileIo.open(filePath, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      await fileIo.write(file.fd, content.buffer);
      await fileIo.close(file);

      // 通知上传完成，参考 PPSSPP 的 g_OSD.Show(OSDType::MESSAGE_SUCCESS, ...) 实现
      hilog.info(DOMAIN, TAG, `File transfer complete: ${safePath}`);
      this.notifyUploadComplete(safePath, content.length);

    } catch (err) {
      hilog.error(DOMAIN, TAG, `Failed to save file: ${(err as Error).message}`);
    }
  }

  /**
   * 获取上传页面 HTML
   * 移植自 PPSSPP 的上传页面实现
   */
  private getUploadPageHtml(): string {
    // 获取简化的目录显示路径
    let displayPath = this.uploadPath;
    const downloadMatch = this.uploadPath.match(/\/storage\/Users\/[^/]+\/(.+)/);
    if (downloadMatch) {
      displayPath = '~/' + downloadMatch[1];
    } else {
      const downloadIndex = this.uploadPath.indexOf('/Download/');
      if (downloadIndex >= 0) {
        displayPath = '~' + this.uploadPath.substring(downloadIndex);
      }
    }

    // 获取设备名称，参考 PPSSPP 的实现
    // 优先使用 marketName（如 "Mate 60"），如果为空则使用 productModel（如 "ALN-AL00"）
    let deviceName = deviceInfo.marketName || deviceInfo.productModel || 'NDS';

    return `<!DOCTYPE html>
<html lang="zh-CN">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${I18n.t('web_upload_title')}</title>
  <style>
    body {
      font-family: system-ui, sans-serif;
      background: #e7f1ff;
      color: #333;
      padding: 2em;
      max-width: 600px;
      margin: auto;
    }

    h1 {
      text-align: center;
      color: #444;
    }

    .section {
      margin-bottom: 1em;
    }

    input[type="file"] {
      display: block;
      margin: 0.5em 0;
    }

    button {
      display: inline-block;
      padding: 0.6em 1.2em;
      font-size: 1em;
      border: none;
      border-radius: 6px;
      background-color: #4a90e2;
      color: white;
      cursor: pointer;
      transition: background 0.2s;
      margin-right: 0.5em;
    }

    #uploadBtn:enabled {
      background-color: #3aa270;
    }

    button:disabled {
      background-color: #ccc;
      cursor: not-allowed;
    }

    button:hover:not(:disabled) {
      background-color: #357ab8;
    }

    .btn {
      display: inline-block;
      padding: 0.6em 1.2em;
      font-size: 1em;
      border: none;
      border-radius: 6px;
      background-color: #4a90e2;
      color: white;
      cursor: pointer;
      transition: background 0.2s;
      margin-right: 0.5em;
    }

    .btn:hover {
      background-color: #357ab8;
    }

    #fileList {
      margin-top: 0.5em;
      font-size: 0.95em;
      color: #333;
    }

    progress {
      width: 100%;
      height: 20px;
      margin-top: 0.5em;
      display: none;
    }

    #status {
      margin-top: 0.5em;
      font-weight: 500;
    }

    #error {
      color: #d33;
      margin-top: 0.5em;
    }

    .btn input[type="file"] {
      display: none;
    }

    #resetBtn {
      display: none;
    }

    .drag-over {
      border: 2px dashed #4a90e2;
      background-color: #f0f8ff;
    }

    .drop-zone {
      border: 2px dashed #ccc;
      border-radius: 10px;
      padding: 40px 20px;
      text-align: center;
      margin: 1em 0;
      background-color: #fafafa;
      transition: all 0.3s ease;
      display: block;
    }

    .drop-zone-text {
      color: #666;
      font-size: 1.1em;
      margin: 0.5em 0;
    }

    .fixed-width {
      font-family: monospace;
      background: #eee;
      padding: 2px 4px;
      border-radius: 4px;
    }
  </style>
</head>
<body>
  <h1>${I18n.tf1('web_upload_heading', 'device', deviceName)}</h1>

  <p>${I18n.t('web_upload_target_dir')}<span class="fixed-width">${displayPath}</span></p>

  <div class="section">
    <label class="btn">
      ${I18n.t('web_upload_select_files')}
      <input type="file" id="fileInput" multiple hidden>
    </label>
    <label class="btn">
      ${I18n.t('web_upload_select_folder')}
      <input type="file" id="folderInput" webkitdirectory multiple>
    </label>
    <button id="resetBtn">
      ${I18n.t('web_upload_reset')}
    </button>
  </div>

  <div id="dropZone" class="drop-zone">
    <div class="drop-zone-text">
      ${I18n.t('web_upload_drop_hint')}
    </div>
  </div>

  <div id="fileList"></div>

  <div id="uploadedSection" style="display: none;">
    <h3>${I18n.t('web_upload_uploaded_section')}</h3>
    <div id="uploadedList"></div>
  </div>

  <div class="section">
    <button id="uploadBtn" disabled>${I18n.t('web_upload_start')}</button>
  </div>

  <progress id="progressBar" value="0" max="100"></progress>
  <div id="status"></div>
  <div id="error"></div>

  <script>
    (() => {
      // i18n strings injected from server
      const I18N_UPLOADED_FMT = "${I18n.t('web_upload_uploaded_fmt')}";
      const I18N_SELECTED_FMT = "${I18n.t('web_upload_selected_fmt')}";
      const I18N_SKIPPED_FMT = "${I18n.t('web_upload_skipped_fmt')}";
      const I18N_PROGRESS_FMT = "${I18n.t('web_upload_progress_fmt')}";
      const I18N_ERR_CONNECTION = "${I18n.t('web_upload_err_connection')}";
      const I18N_ERR_BAD_REQUEST = "${I18n.t('web_upload_err_bad_request')}";
      const I18N_ERR_DISK_FULL = "${I18n.t('web_upload_err_disk_full')}";
      const I18N_ERR_STATUS_FMT = "${I18n.t('web_upload_err_status_fmt')}";
      const I18N_ALL_DONE = "${I18n.t('web_upload_all_done')}";
      const I18N_UPLOAD_FAILED = "${I18n.t('upload_failed_generic')}";
      const I18N_MORE_UPLOADED_FMT = "${I18n.t('web_upload_more_uploaded_fmt')}";
      const I18N_MORE_PENDING_FMT = "${I18n.t('web_upload_more_pending_fmt')}";
      const I18N_DONE_MARK = "${I18n.t('web_upload_done_mark')}";
      const I18N_FILES_FMT = "${I18n.t('web_upload_files_fmt')}";
      const I18N_SKIPPED_CHECK = "${I18n.t('web_upload_skipped_check')}";

      function fmt(template, params) {
        let result = template;
        for (const key of Object.keys(params)) {
          result = result.replace("${" + key + "}", String(params[key]));
        }
        return result;
      }

      const fileInput = document.getElementById("fileInput");
      const folderInput = document.getElementById("folderInput");
      const uploadBtn = document.getElementById("uploadBtn");
      const resetBtn = document.getElementById("resetBtn");
      const fileListDiv = document.getElementById("fileList");
      const uploadedSection = document.getElementById("uploadedSection");
      const uploadedListDiv = document.getElementById("uploadedList");
      const dropZone = document.getElementById("dropZone");
      const progressBar = document.getElementById("progressBar");
      const statusDiv = document.getElementById("status");
      const errorDiv = document.getElementById("error");

      let files = [];
      let uploadedFiles = [];
      let droppedFiles = [];
      const MAX_LIST_ITEMS = 200;
      const MAX_BATCH_FILES = 50;
      const MAX_BATCH_BYTES = 50 * 1024 * 1024;

      function formatBytes(bytes, decimals = 2) {
        if (bytes === 0) return '0 B';
        const k = 1024;
        const units = ['B', 'KB', 'MB', 'GB', 'TB', 'PB'];
        const i = Math.floor(Math.log(bytes) / Math.log(k));
        const size = parseFloat((bytes / Math.pow(k, i)).toFixed(decimals));
        return size + ' ' + units[i];
      }

      function updateUploadedList() {
        uploadedListDiv.innerHTML = "";
        if (uploadedFiles.length > 0) {
          uploadedSection.style.display = "block";
          const summary = document.createElement("div");
          summary.textContent = fmt(I18N_UPLOADED_FMT, {count: uploadedFiles.length});
          uploadedListDiv.appendChild(summary);
          const list = document.createElement("ul");
          const display = uploadedFiles.slice(-MAX_LIST_ITEMS);
          display.forEach(f => {
            const li = document.createElement("li");
            const formattedBytes = formatBytes(f.size, 2);
            const name = f.webkitRelativePath || f.name;
            li.textContent = name + " (" + formattedBytes + ") - " + I18N_DONE_MARK;
            li.style.color = "#2d7a2d";
            list.appendChild(li);
          });
          if (uploadedFiles.length > display.length) {
            const li = document.createElement("li");
            li.textContent = fmt(I18N_MORE_UPLOADED_FMT, {count: uploadedFiles.length - display.length});
            list.appendChild(li);
          }
          uploadedListDiv.appendChild(list);
        } else {
          uploadedSection.style.display = "none";
        }
      }

      function updateFileList() {
        files = [...fileInput.files, ...folderInput.files, ...droppedFiles];
        fileListDiv.innerHTML = "";
        if (files.length > 0) {
          uploadBtn.disabled = false;
          resetBtn.style.display = "inline-block";
          const summary = document.createElement("div");
          const totalBytes = files.reduce((sum, f) => sum + (f.size || 0), 0);
          summary.textContent = fmt(I18N_SELECTED_FMT, {count: files.length, size: formatBytes(totalBytes, 2)});
          fileListDiv.appendChild(summary);
          const list = document.createElement("ul");
          const display = files.slice(0, MAX_LIST_ITEMS);
          display.forEach(f => {
            const li = document.createElement("li");
            const formattedBytes = formatBytes(f.size, 2);
            const name = f.webkitRelativePath || f.name;
            li.textContent = name + " (" + formattedBytes + ")";
            list.appendChild(li);
          });
          if (files.length > display.length) {
            const li = document.createElement("li");
            li.textContent = fmt(I18N_MORE_PENDING_FMT, {count: files.length - display.length});
            list.appendChild(li);
          }
          fileListDiv.appendChild(list);
        } else {
          uploadBtn.disabled = true;
          resetBtn.style.display = "none";
        }
      }

      fileInput.addEventListener("change", updateFileList);
      folderInput.addEventListener("change", updateFileList);

      dropZone.addEventListener("dragover", (e) => {
        e.preventDefault();
        dropZone.classList.add("drag-over");
      });

      dropZone.addEventListener("dragleave", (e) => {
        e.preventDefault();
        dropZone.classList.remove("drag-over");
      });

      dropZone.addEventListener("drop", (e) => {
        e.preventDefault();
        dropZone.classList.remove("drag-over");

        const dt = e.dataTransfer;
        const allFiles = Array.from(dt.files);
        const validFiles = allFiles.filter(file => file.size > 0);

        if (allFiles.length > validFiles.length) {
          const filteredCount = allFiles.length - validFiles.length;
          statusDiv.textContent = fmt(I18N_SKIPPED_FMT, {count: filteredCount});
          setTimeout(() => {
            if (statusDiv.textContent.includes(I18N_SKIPPED_CHECK)) {
              statusDiv.textContent = "";
            }
          }, 8000);
        }

        droppedFiles = [...droppedFiles, ...validFiles];
        updateFileList();
      });

      document.addEventListener("dragover", (e) => {
        e.preventDefault();
      });

      document.addEventListener("drop", (e) => {
        e.preventDefault();
      });

      resetBtn.addEventListener("click", () => {
        fileInput.value = "";
        folderInput.value = "";
        files = [];
        droppedFiles = [];
        uploadedFiles = [];
        updateFileList();
        updateUploadedList();
      });

      uploadBtn.addEventListener("click", async () => {
        if (files.length === 0) return;

        uploadBtn.disabled = true;
        errorDiv.textContent = "";
        statusDiv.textContent = "";
        progressBar.style.display = "block";
        progressBar.value = 0;

        const filesToUpload = [...files];
        const totalCount = filesToUpload.length;
        const totalBytes = filesToUpload.reduce((sum, f) => sum + (f.size || 0), 0);
        let completedCount = 0;
        let completedBytes = 0;

        fileInput.value = "";
        folderInput.value = "";
        droppedFiles = [];
        files = [];

        function delay(ms) {
          return new Promise(resolve => setTimeout(resolve, ms));
        }

        function sumBytes(fileArray) {
          return fileArray.reduce((sum, f) => sum + (f.size || 0), 0);
        }

        function makeBatch(queue, startIndex) {
          let batch = [];
          let batchBytes = 0;
          let i = startIndex;
          while (i < queue.length && batch.length < MAX_BATCH_FILES) {
            const f = queue[i];
            const s = f.size || 0;
            if (batch.length > 0 && batchBytes + s > MAX_BATCH_BYTES) break;
            batch.push(f);
            batchBytes += s;
            i++;
            if (batchBytes >= MAX_BATCH_BYTES) break;
          }
          if (batch.length === 0 && i < queue.length) {
            batch = [queue[i]];
            i++;
          }
          return { batch, nextIndex: i, batchBytes };
        }

        function uploadBatchRequest(batchFiles, baseBytes, baseCount, batchBytes) {
          return new Promise((resolve, reject) => {
            const xhr = new XMLHttpRequest();
            xhr.open("POST", "/upload_file");

            xhr.upload.onprogress = e => {
              if (!e.lengthComputable) return;
              const overallBytes = baseBytes + (batchBytes > 0 ? (e.loaded / e.total) * batchBytes : 0);
              if (totalBytes > 0) {
                progressBar.value = Math.max(0, Math.min(100, (overallBytes / totalBytes) * 100));
              } else {
                progressBar.value = 100;
              }

              const currentName = batchFiles.length === 1 ? (batchFiles[0].webkitRelativePath || batchFiles[0].name) : fmt(I18N_FILES_FMT, {count: batchFiles.length});
              statusDiv.textContent = fmt(I18N_PROGRESS_FMT, {name: currentName, done: baseCount, total: totalCount});
            };

            xhr.onload = () => {
              if (xhr.status >= 200 && xhr.status < 300) {
                resolve();
                return;
              }
              let msg;
              switch (xhr.status) {
                case 0: msg = I18N_ERR_CONNECTION; break;
                case 400: msg = I18N_ERR_BAD_REQUEST; break;
                case 500: msg = I18N_ERR_DISK_FULL; break;
                default: msg = fmt(I18N_ERR_STATUS_FMT, {status: xhr.status}); break;
              }
              reject({ status: xhr.status, message: msg });
            };

            xhr.onerror = () => reject({ status: 0, message: I18N_ERR_CONNECTION });

            const formData = new FormData();
            for (const f of batchFiles) {
              formData.append("file", f, f.webkitRelativePath || f.name);
            }
            xhr.send(formData);
          });
        }

        async function uploadBatchWithRetries(batchFiles, baseBytes, baseCount, batchBytes) {
          const maxAttempts = 3;
          let lastErr = null;
          for (let attempt = 1; attempt <= maxAttempts; attempt++) {
            try {
              await uploadBatchRequest(batchFiles, baseBytes, baseCount, batchBytes);
              return;
            } catch (err) {
              lastErr = err;
              const status = err && typeof err.status === "number" ? err.status : 0;
              const retryable = status === 0 || status === 503;
              if (!retryable || attempt === maxAttempts) break;
              await delay(500 * attempt * attempt);
            }
          }
          throw lastErr || { status: 0, message: I18N_UPLOAD_FAILED };
        }

        async function processBatch(batchFiles) {
          const batchBytes = sumBytes(batchFiles);
          const baseBytes = completedBytes;
          const baseCount = completedCount;

          try {
            await uploadBatchWithRetries(batchFiles, baseBytes, baseCount, batchBytes);
            completedCount += batchFiles.length;
            completedBytes += batchBytes;
            uploadedFiles.push(...batchFiles);
            progressBar.value = totalBytes > 0 ? (completedBytes / totalBytes) * 100 : 100;
            updateUploadedList();
            return;
          } catch (err) {
            if (batchFiles.length <= 1) {
              throw err;
            }
            const mid = Math.floor(batchFiles.length / 2);
            await processBatch(batchFiles.slice(0, mid));
            await processBatch(batchFiles.slice(mid));
          }
        }

        let index = 0;
        try {
          while (index < filesToUpload.length) {
            const { batch, nextIndex } = makeBatch(filesToUpload, index);
            index = nextIndex;
            await processBatch(batch);
          }
        } catch (err) {
          files = filesToUpload.slice(completedCount);
          updateFileList();
          errorDiv.textContent = err && err.message ? err.message : I18N_UPLOAD_FAILED;
          progressBar.style.display = "none";
          uploadBtn.disabled = false;
          return;
        }

        updateFileList();
        statusDiv.textContent = I18N_ALL_DONE;
        progressBar.style.display = "none";
      });
    })();
  </script>
</body>
</html>`;
  }

}
