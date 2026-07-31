/* -*- C++ -*-
 * 
 *  ONScripter_sound.cpp - Methods for playing sound
 *
 *  Copyright (c) 2001-2018 Ogapee. All rights reserved.
 *            (c) 2014-2019 jh10001 <jh10001@live.cn>
 *
 *  ogapee@aqua.dti2.ne.jp
 *
 *  This program is free software; you can redistribute it and/or modify
 *  it under the terms of the GNU General Public License as published by
 *  the Free Software Foundation; either version 2 of the License, or
 *  (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *  GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License
 *  along with this program; if not, write to the Free Software
 *  Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA  02111-1307  USA
 */

#include "ONScripter.h"
#include "kitchensink2/kitplayer.h"
#include <new>

extern bool ext_music_play_once_flag;

extern "C"{
    extern void musicFinishCallback();
    extern Uint32 SDLCALL cdaudioCallback( Uint32 interval, void *param );
}
extern void midiCallback( int sig );
extern SDL_TimerID timer_cdaudio_id;

extern SDL_TimerID timer_bgmfade_id;

#define TMP_MUSIC_FILE "tmp.mus"

int ONScripter::playSound(const char *filename, int format, bool loop_flag, int channel)
{
    if ( !audio_open_flag ) return SOUND_NONE;

    long length = script_h.cBR->getFileLength( filename );
    if (length == 0) return SOUND_NONE;
    if (!mode_wave_demo_flag &&
        ((skip_mode & SKIP_NORMAL) || ctrl_pressed_status) && (format & SOUND_CHUNK) &&
        ((channel < ONS_MIX_CHANNELS) || (channel == MIX_WAVE_CHANNEL))) {
           return SOUND_NONE;
    }

    unsigned char *buffer;

    if (format & SOUND_MUSIC && 
        length == music_buffer_length &&
        music_buffer ){
        buffer = music_buffer;
    }
    else{
        buffer = new(std::nothrow) unsigned char[length];
        if (buffer == NULL){
            SDL_LogError(SDL_LOG_CATEGORY_ERROR ,"failed to load [%s] because file size [%lu] is too large.\n", filename, length);
            return SOUND_NONE;
        }
        script_h.cBR->getFile( filename, buffer );
    }
    
    if (format & SOUND_MUSIC){
        music_info = Mix_LoadMUS_RW( SDL_RWFromMem( buffer, length ), 0);
        if (music_info == NULL) {
            SDL_LogError(SDL_LOG_CATEGORY_ERROR , "can't load music \"%s\": %s\n", filename, Mix_GetError());
        }
        Mix_VolumeMusic( music_volume );
        if ( music_info && Mix_PlayMusic( music_info, (music_play_loop_flag&&music_loopback_offset==0.0)?-1:0 ) == 0 ){
            music_buffer = buffer;
            music_buffer_length = length;
            return SOUND_MUSIC;
        }
        Mix_HookMusicFinished(musicFinishCallback);
    }
    
    if (format & SOUND_CHUNK){
        Mix_Chunk *chunk = Mix_LoadWAV_RW(SDL_RWFromMem(buffer, length), 1);
        if (chunk == NULL) {
            SDL_LogError(SDL_LOG_CATEGORY_ERROR ,"can't load chunk \"%s\": %s\n", filename, Mix_GetError());
        }
        if (chunk && playWave(chunk, format, loop_flag, channel) == 0){
            delete[] buffer;
            return SOUND_CHUNK;
        }
    }

    /* check WMA */
    if ( buffer[0] == 0x30 && buffer[1] == 0x26 &&
         buffer[2] == 0xb2 && buffer[3] == 0x75 ){
        delete[] buffer;
        return SOUND_OTHER;
    }

    if (format & SOUND_MIDI){
        FILE *fp;
        if ( (fp = fopen(TMP_MUSIC_FILE, "wb", true)) == NULL){
            SDL_LogError(SDL_LOG_CATEGORY_ERROR ,"can't open temporaly MIDI file %s\n", TMP_MUSIC_FILE);
        }
        else{
            fwrite(buffer, 1, length, fp);
            fclose( fp );
            ext_music_play_once_flag = !loop_flag;
            if (playMIDI(loop_flag) == 0){
                delete[] buffer;
                return SOUND_MIDI;
            }
        }
    }

    delete[] buffer;
    
    return SOUND_OTHER;
}

void ONScripter::playCDAudio()
{
    char filename[256];
    sprintf( filename, "cd\\track%2.2d.mp3", current_cd_track );
    int ret = playSound( filename, SOUND_MUSIC, cd_play_loop_flag );
    if (ret == SOUND_MUSIC) return;

    sprintf( filename, "cd\\track%2.2d.ogg", current_cd_track );
    ret = playSound( filename, SOUND_MUSIC, cd_play_loop_flag );
    if (ret == SOUND_MUSIC) return;

    sprintf( filename, "cd\\track%2.2d.wav", current_cd_track );
    ret = playSound( filename, SOUND_MUSIC|SOUND_CHUNK, cd_play_loop_flag, MIX_BGM_CHANNEL );
}

int ONScripter::playWave(Mix_Chunk *chunk, int format, bool loop_flag, int channel)
{
    if (!chunk) return -1;

    Mix_Pause( channel );
    if      (channel == 0)               Mix_Volume( channel, voice_volume * MIX_MAX_VOLUME / 100 );
    else if (channel == MIX_BGM_CHANNEL) Mix_Volume( channel, music_volume * MIX_MAX_VOLUME / 100 );
    else                                 Mix_Volume( channel, se_volume * MIX_MAX_VOLUME / 100 );

    if ( !(format & SOUND_PRELOAD) )
        Mix_PlayChannel( channel, chunk, loop_flag?-1:0 );

    if ( wave_sample[channel] ) Mix_FreeChunk( wave_sample[channel] );
    wave_sample[channel] = chunk;

    return 0;
}

int ONScripter::playMIDI(bool loop_flag)
{
    Mix_SetMusicCMD(midi_cmd);
    
    char midi_filename[256];
    sprintf(midi_filename, "%s%s", save_dir?save_dir:archive_path, TMP_MUSIC_FILE);
    FILE *_fp = fopen(midi_filename, "rb");
    if(!_fp) return -1;
    SDL_RWops *_rwops = SDL_RWFromFP(_fp, SDL_TRUE);
    if(!_rwops) return -1;
    if ((midi_info = Mix_LoadMUS_RW(_rwops, SDL_TRUE)) == NULL) return -1;

    int midi_looping = loop_flag ? -1 : 0;
    
    Mix_VolumeMusic(music_volume);
    Mix_PlayMusic(midi_info, midi_looping);
    current_cd_track = -2; 
    
    return 0;
}

#define AUDIO_BUFFER_SIZE (1024 * 32)
#define ATLAS_WIDTH 4096
#define ATLAS_HEIGHT 4096
#define ATLAS_MAX 1024
#include <kitchensink2/kitchensink.h>

static void find_viewport_size(int sw, int sh, int vw, int vh, int *rw, int *rh) {
    float r_x = (float)sw / (float)vw;
    float r_y = (float)sh / (float)vh;
    float r_t = r_x < r_y ? r_x : r_y;
    *rw = vw * r_t;
    *rh = vh * r_t;
}
static void render_gui(SDL_Renderer *renderer, double percent) {
    int size_w, size_h;
    SDL_RenderGetLogicalSize(renderer, &size_w, &size_h);
    SDL_SetRenderDrawColor(renderer, 50, 50, 50, 255);
    SDL_Rect progress_border;
    progress_border.x = 28;
    progress_border.y = size_h - 61;
    progress_border.w = size_w - 57;
    progress_border.h = 22;
    SDL_RenderFillRect(renderer, &progress_border);
    SDL_SetRenderDrawColor(renderer, 155, 155, 155, 255);
    SDL_Rect progress_bottom;
    progress_bottom.x = 30;
    progress_bottom.y = size_h - 60;
    progress_bottom.w = size_w - 60;
    progress_bottom.h = 20;
    SDL_RenderFillRect(renderer, &progress_bottom);
    SDL_SetRenderDrawColor(renderer, 100, 100, 100, 255);
    SDL_Rect progress_top;
    progress_top.x = 30;
    progress_top.y = size_h - 60;
    progress_top.w = (size_w - 60) * percent;
    progress_top.h = 20;
    SDL_RenderFillRect(renderer, &progress_top);
}
int ONScripter::playVideo(const char *filename, bool click_flag, bool loop_flag)
{
    if(!video) {
        SDL_Log( "playVideo: skip %s with --no-video option \n", filename);
        return 0;
    }
    
    unsigned long length = script_h.cBR->getFileLength( filename );
    if (length == 0){
        SDL_LogError(SDL_LOG_CATEGORY_ERROR , " *** can't find file [%s] ***\n", filename );
        return 0;
    }
    
    // fullpath
    char *absolute_filename = new char[ strlen(archive_path) + strlen(filename) + 1 ];
    sprintf( absolute_filename, "%s%s", archive_path, filename );
    for (int i=0;i<strlen( absolute_filename );i++) {
        if ( absolute_filename[i] == '/' || absolute_filename[i] == '\\' )
            absolute_filename[i] = DELIMITER;
    }
    // Kit_Init
    int err = Kit_Init(KIT_INIT_NETWORK | KIT_INIT_HW_DECODE);
    Kit_SetHint(KIT_HINT_VIDEO_BUFFER_FRAMES, 1);
    Kit_Source *src = Kit_CreateSourceFromRW(SDL_RWFromFile((const char*)absolute_filename, "rb"));
    if(src == NULL) {
        printf("Unable to load file '%s': %s\n", filename, Kit_GetError());
        return 0;
    }
    Kit_SourceStreamInfo source_info;
    printf("Source streams:\n");
    for(int i = 0; i < Kit_GetSourceStreamCount(src); i++) {
        err = Kit_GetSourceStreamInfo(src, &source_info, i);
        if(err) {
            printf("Unable to fetch stream #%d information: %s.\n", i, Kit_GetError());
            return 0;
        }
        printf(" * Stream #%d: %s\n", i, Kit_GetKitStreamTypeString(source_info.type));
    }

    // Player
    Kit_Player *player = Kit_CreatePlayer(
        src,
        Kit_GetBestSourceStream(src, KIT_STREAMTYPE_VIDEO),
        Kit_GetBestSourceStream(src, KIT_STREAMTYPE_AUDIO),
        Kit_GetBestSourceStream(src, KIT_STREAMTYPE_SUBTITLE),
        NULL,
        NULL,
        1280,
        720
    );
    if(player == NULL) {
        printf("Unable to create player: %s\n", Kit_GetError());
        return 0;
    }
    Kit_PlayerInfo player_info;
    Kit_GetPlayerInfo(player, &player_info);
    if(Kit_GetPlayerVideoStream(player) == -1) {
        printf("File contains no video!\n");
        return 0;
    }
    printf("Media information:\n");
    if(Kit_GetPlayerAudioStream(player) >= 0) {
        fprintf(
            stderr,
            " * Audio: %s (%s), threads=%d, %dHz, %dch, %db, %s\n",
            player_info.audio_codec.name,
            player_info.audio_codec.description,
            player_info.video_codec.threads,
            player_info.audio_format.sample_rate,
            player_info.audio_format.channels,
            player_info.audio_format.bytes,
            player_info.audio_format.is_signed ? "signed" : "unsigned"
        );
    }
    if(Kit_GetPlayerVideoStream(player) >= 0) {
        fprintf(
            stderr,
            " * Video: %s (%s), threads=%d, %dx%d, hardware=%s\n",
            player_info.video_codec.name,
            player_info.video_codec.description,
            player_info.video_codec.threads,
            player_info.video_format.width,
            player_info.video_format.height,
            Kit_GetHardwareDecoderTypeString(player_info.video_format.hw_device_type)
        );
    }
    if(Kit_GetPlayerSubtitleStream(player) >= 0) {
        fprintf(
            stderr,
            " * Subtitle: %s (%s), threads=%d\n",
            player_info.subtitle_codec.name,
            player_info.subtitle_codec.description,
            player_info.video_codec.threads
        );
    }
    int num, den;
    if(Kit_GetPlayerAspectRatio(player, &num, &den) == 0) {
        printf("Aspect ratio: %d:%d\n", num, den);
    }
    printf("Duration: %f seconds\n", Kit_GetPlayerDuration(player));

    // Init audio
    SDL_AudioSpec wanted_spec, audio_spec;
    SDL_AudioDeviceID audio_dev;
    SDL_memset(&wanted_spec, 0, sizeof(wanted_spec));
    wanted_spec.freq = player_info.audio_format.sample_rate;
    wanted_spec.format = player_info.audio_format.format;
    wanted_spec.channels = player_info.audio_format.channels;
    audio_dev = SDL_OpenAudioDevice(NULL, 0, &wanted_spec, &audio_spec, 0);
    SDL_PauseAudioDevice(audio_dev, 0);
    printf("Texture type: %s\n", Kit_GetSDLPixelFormatString(player_info.video_format.format));
    printf("Audio format: %s\n", Kit_GetSDLAudioFormatString(player_info.audio_format.format));
    printf("Subtitle format: %s\n", Kit_GetSDLPixelFormatString(player_info.subtitle_format.format));
    
    // Initialize video texture. This will probably end up as YV12 most of the time.
    SDL_SetHint(SDL_HINT_RENDER_SCALE_QUALITY, "linear");
    SDL_Texture *video_tex = SDL_CreateTexture(
        renderer,
        player_info.video_format.format,
        SDL_TEXTUREACCESS_STATIC,
        player_info.video_format.width,
        player_info.video_format.height
    );
    if(video_tex == NULL) {
        printf("Error while attempting to create a video texture\n");
        return 0;
    }

    // Clear screen with black
    if(!ff_audio_buf)
        ff_audio_buf = new char[AUDIO_BUFFER_SIZE];
    int mouse_y = 0;
    int size_w = 0;
    int size_h = 0;
    int screen_w = 0;
    int screen_h = 0;
    int tick = 0;
    SDL_Rect video_area = {0, 0, 0, 0};
    SDL_GetWindowSize(window, &screen_w, &screen_h);
    find_viewport_size(
        screen_w, screen_h, player_info.video_format.width, player_info.video_format.height, &size_w, &size_h
    );
    int save_game_logical_w, save_game_logical_h;
    SDL_RenderGetLogicalSize(renderer, &save_game_logical_w, &save_game_logical_h);
    SDL_RenderSetLogicalSize(renderer, size_w, size_h);
    Kit_SetPlayerScreenSize(player, size_w, size_h);

    // Start playback
    Kit_PlayerPlay(player);
    bool done_flag = false;
    while(!done_flag){
        Kit_PlayerState currStatus = Kit_GetPlayerState(player);
        if(currStatus == KIT_STOPPED) {
            done_flag = true;
            continue;
        }

        // event
        SDL_Event event;
        while( SDL_PollEvent( &event ) ){
            switch (event.type){
              case SDL_KEYUP:
                if ( ((SDL_KeyboardEvent *)&event)->keysym.sym == SDLK_RETURN ||
                     ((SDL_KeyboardEvent *)&event)->keysym.sym == SDLK_SPACE ||
                     ((SDL_KeyboardEvent *)&event)->keysym.sym == SDLK_ESCAPE )
                    done_flag = true;
                if ( ((SDL_KeyboardEvent *)&event)->keysym.sym == SDLK_RCTRL)
                    ctrl_pressed_status &= ~0x01;
                    
                if ( ((SDL_KeyboardEvent *)&event)->keysym.sym == SDLK_LCTRL)
                    ctrl_pressed_status &= ~0x02;
                break;
              case SDL_MOUSEBUTTONUP:
                done_flag = true;
                break;
              default:
                break;
            }
        }
    
        // audio
        int queued = SDL_GetQueuedAudioSize(audio_dev);
        if(queued < AUDIO_BUFFER_SIZE) {
            int need = AUDIO_BUFFER_SIZE - queued;
            while(need > 0) {
                int retLen = Kit_GetPlayerAudioData(player, queued, (unsigned char *)ff_audio_buf, AUDIO_BUFFER_SIZE);
                need -= retLen;
                if(retLen > 0) {
                    SDL_QueueAudio(audio_dev, ff_audio_buf, retLen);
                } else {
                    break;
                }
            }
            if(SDL_GetQueuedAudioSize(audio_dev) > 0) {
                SDL_PauseAudioDevice(audio_dev, 0);
            }
        }

        // video
        SDL_SetRenderDrawColor(renderer, 0, 0, 0, 0);
        SDL_RenderClear(renderer);
        Kit_GetPlayerVideoSDLTexture(player, video_tex, &video_area);
        SDL_RenderCopy(renderer, video_tex, &video_area, NULL);
        double percent = Kit_GetPlayerPosition(player) / Kit_GetPlayerDuration(player);
        render_gui(renderer, percent);
        SDL_RenderPresent(renderer);
        if(percent >= 1) done_flag = true;
    }
    SDL_RenderSetLogicalSize(renderer, save_game_logical_w, save_game_logical_h);
    return 0;
}

void ONScripter::stopBGM( bool continue_flag )
{
    removeBGMFadeEvent();
    if (timer_bgmfade_id) SDL_RemoveTimer( timer_bgmfade_id );
    timer_bgmfade_id = 0;
    mp3fadeout_duration_internal = 0;
    
    if ( wave_sample[MIX_BGM_CHANNEL] ){
        Mix_Pause( MIX_BGM_CHANNEL );
        Mix_FreeChunk( wave_sample[MIX_BGM_CHANNEL] );
        wave_sample[MIX_BGM_CHANNEL] = NULL;
    }

    if ( music_info ){
        ext_music_play_once_flag = true;
        Mix_HaltMusic();
        Mix_FreeMusic( music_info );
        music_info = NULL;
    }

    if ( midi_info ){
        ext_music_play_once_flag = true;
        Mix_HaltMusic();
        Mix_FreeMusic( midi_info );
        midi_info = NULL;
    }

    if ( !continue_flag ){
        setStr( &music_file_name, NULL );
        music_play_loop_flag = false;
        if (music_buffer){
            delete[] music_buffer;
            music_buffer = NULL;
        }

        setStr( &midi_file_name, NULL );
        midi_play_loop_flag = false;

        current_cd_track = -1;
    }
}

void ONScripter::stopAllDWAVE()
{
    for (int ch=0; ch<ONS_MIX_CHANNELS ; ch++)
        if ( wave_sample[ch] ){
            Mix_Pause( ch );
            Mix_FreeChunk( wave_sample[ch] );
            wave_sample[ch] = NULL;
        }
}

void ONScripter::playClickVoice()
{
    if      ( clickstr_state == CLICK_NEWPAGE ){
        if ( clickvoice_file_name[CLICKVOICE_NEWPAGE] )
            playSound(clickvoice_file_name[CLICKVOICE_NEWPAGE], 
                      SOUND_CHUNK, false, MIX_WAVE_CHANNEL);
    }
    else if ( clickstr_state == CLICK_WAIT ){
        if ( clickvoice_file_name[CLICKVOICE_NORMAL] )
            playSound(clickvoice_file_name[CLICKVOICE_NORMAL], 
                      SOUND_CHUNK, false, MIX_WAVE_CHANNEL);
    }
}
