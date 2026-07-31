// Copyright 2017 Masaki Hara. See the COPYRIGHT
// file at the top-level directory of this distribution.
//
// Licensed under the Apache License, Version 2.0 <LICENSE-APACHE or
// http://www.apache.org/licenses/LICENSE-2.0> or the MIT license
// <LICENSE-MIT or http://opensource.org/licenses/MIT>, at your
// option. This file may not be copied, modified, or distributed
// except according to those terms.

#include "gl_misc.h"

/*
GLuint compileShaders(const char *vsh_source, const char *fsh_source) {
  GLuint vsh = glCreateShader(GL_VERTEX_SHADER);
  glShaderSource(vsh, 1, &vsh_source, NULL);
  glCompileShader(vsh);
  {
    int compilation_status;
    glGetShaderiv(vsh, GL_COMPILE_STATUS, &compilation_status);
    if(!compilation_status) {
      char compilation_log[512] = {0};
      glGetShaderInfoLog(vsh, sizeof(compilation_log), NULL, compilation_log);
      fprintf(stderr, "vertex shader compile error:\n%s\n", compilation_log);
      exit(1);
    }
  }

  GLuint fsh = glCreateShader(GL_FRAGMENT_SHADER);
  glShaderSource(fsh, 1, &fsh_source, NULL);
  glCompileShader(fsh);
  {
    int compilation_status;
    glGetShaderiv(fsh, GL_COMPILE_STATUS, &compilation_status);
    if(!compilation_status) {
      char compilation_log[512] = {0};
      glGetShaderInfoLog(fsh, sizeof(compilation_log), NULL, compilation_log);
      fprintf(stderr, "fragment shader compile error:\n%s\n", compilation_log);
      exit(1);
    }
  }

  GLuint shader = glCreateProgram();
  glAttachShader(shader, vsh);
  glAttachShader(shader, fsh);
  glLinkProgram(shader);
  {
    int link_status;
    glGetProgramiv(shader, GL_LINK_STATUS, &link_status);
    if(!link_status) {
      char link_log[512] = {0};
      glGetProgramInfoLog(shader, sizeof(link_log), NULL, link_log);
      fprintf(stderr, "shader link error:\n%s\n", link_log);
      exit(1);
    }
  }

  glDeleteShader(vsh);
  glDeleteShader(fsh);

  return shader;
}

void gl_draw_rect(
    double x0, double y0, double x1, double y1,
    double tx0, double ty0, double tx1, double ty1) {
  if(x1 < x0 || y1 < y0) return;
  glBegin(GL_TRIANGLE_STRIP);
  glTexCoord2f(tx0, ty0);
  glVertex3f(x0, y0, 0.0f);
  glTexCoord2f(tx1, ty0);
  glVertex3f(x1, y0, 0.0f);
  glTexCoord2f(tx0, ty1);
  glVertex3f(x0, y1, 0.0f);
  glTexCoord2f(tx1, ty1);
  glVertex3f(x1, y1, 0.0f);
  glEnd();
}
*/

static GLuint shader_program = 0;
static GLint attr_pos = -1;
static GLint attr_texcoord = -1;
static GLint uniform_resolution = -1;
static GLint uniform_windowskin = -1;

static void init_shader() {
    if (shader_program) return;

    const char *vsh_source =
        "#version 100\n"
        "attribute vec2 a_pos;\n"
        "attribute vec2 a_texcoord;\n"
        "uniform vec2 resolution;\n"
        "varying vec2 v_texcoord;\n"
        "void main() {\n"
        "    v_texcoord = a_texcoord;\n"
        "    gl_Position.x = a_pos.x / resolution.x * 2.0 - 1.0;\n"
        "    gl_Position.y = 1.0 - a_pos.y / resolution.y * 2.0;\n"
        "    gl_Position.zw = vec2(0.0, 1.0);\n"
        "}\n";

    const char *fsh_source =
        "#version 100\n"
        "precision mediump float;\n"
        "varying vec2 v_texcoord;\n"
        "uniform sampler2D windowskin;\n"
        "void main() {\n"
        "    vec4 color = texture2D(windowskin, v_texcoord);\n"
        "    gl_FragColor = color;\n"
        "    gl_FragColor.rgb *= gl_FragColor.a;\n"
        "}\n";

    shader_program = compileShaders(vsh_source, fsh_source);

    attr_pos = glGetAttribLocation(shader_program, "a_pos");
    attr_texcoord = glGetAttribLocation(shader_program, "a_texcoord");
    uniform_resolution = glGetUniformLocation(shader_program, "resolution");
    uniform_windowskin = glGetUniformLocation(shader_program, "windowskin");
}

GLuint compileShaders(const char *vsh_source, const char *fsh_source) {
    GLuint vsh = glCreateShader(GL_VERTEX_SHADER);
    glShaderSource(vsh, 1, &vsh_source, NULL);
    glCompileShader(vsh);
    {
        int compilation_status;
        glGetShaderiv(vsh, GL_COMPILE_STATUS, &compilation_status);
        if(!compilation_status) {
            char compilation_log[512] = {0};
            glGetShaderInfoLog(vsh, sizeof(compilation_log), NULL, compilation_log);
            fprintf(stderr, "vertex shader compile error:\n%s\n", compilation_log);
            exit(1);
        }
    }

    GLuint fsh = glCreateShader(GL_FRAGMENT_SHADER);
    glShaderSource(fsh, 1, &fsh_source, NULL);
    glCompileShader(fsh);
    {
        int compilation_status;
        glGetShaderiv(fsh, GL_COMPILE_STATUS, &compilation_status);
        if(!compilation_status) {
            char compilation_log[512] = {0};
            glGetShaderInfoLog(fsh, sizeof(compilation_log), NULL, compilation_log);
            fprintf(stderr, "fragment shader compile error:\n%s\n", compilation_log);
            exit(1);
        }
    }

    GLuint shader = glCreateProgram();
    glAttachShader(shader, vsh);
    glAttachShader(shader, fsh);
    glLinkProgram(shader);
    {
        int link_status;
        glGetProgramiv(shader, GL_LINK_STATUS, &link_status);
        if(!link_status) {
            char link_log[512] = {0};
            glGetProgramInfoLog(shader, sizeof(link_log), NULL, link_log);
            fprintf(stderr, "shader link error:\n%s\n", link_log);
            exit(1);
        }
    }

    glDeleteShader(vsh);
    glDeleteShader(fsh);

    return shader;
}

void gl_draw_rect(
    double x0, double y0, double x1, double y1,
    double tx0, double ty0, double tx1, double ty1) {
    if(x1 < x0 || y1 < y0) return;

    init_shader();

    float vertices[] = {
        (float)x0, (float)y0, (float)tx0, (float)ty0,
        (float)x1, (float)y0, (float)tx1, (float)ty0,
        (float)x0, (float)y1, (float)tx0, (float)ty1,
        (float)x1, (float)y1, (float)tx1, (float)ty1
    };

    unsigned short indices[] = {0, 1, 2, 3};

    GLuint vbo, ibo;
    glGenBuffers(1, &vbo);
    glGenBuffers(1, &ibo);

    glBindBuffer(GL_ARRAY_BUFFER, vbo);
    glBufferData(GL_ARRAY_BUFFER, sizeof(vertices), vertices, GL_STATIC_DRAW);

    glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, ibo);
    glBufferData(GL_ELEMENT_ARRAY_BUFFER, sizeof(indices), indices, GL_STATIC_DRAW);

    int width, height;
    float resolution[2] = {640.0f, 480.0f};

    glUseProgram(shader_program);

    glUniform2fv(uniform_resolution, 1, resolution);
    glUniform1i(uniform_windowskin, 0);

    glEnableVertexAttribArray(attr_pos);
    glEnableVertexAttribArray(attr_texcoord);

    glVertexAttribPointer(attr_pos, 2, GL_FLOAT, GL_FALSE, 4 * sizeof(float), 0);
    glVertexAttribPointer(attr_texcoord, 2, GL_FLOAT, GL_FALSE, 4 * sizeof(float), (void*)(2 * sizeof(float)));

    glDrawElements(GL_TRIANGLE_STRIP, 4, GL_UNSIGNED_SHORT, 0);

    glDisableVertexAttribArray(attr_pos);
    glDisableVertexAttribArray(attr_texcoord);

    glBindBuffer(GL_ARRAY_BUFFER, 0);
    glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, 0);

    glDeleteBuffers(1, &vbo);
    glDeleteBuffers(1, &ibo);
}