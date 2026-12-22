#pragma once
#define GL_GLEXT_PROTOTYPES 0
#include <GL/glcorearb.h>

namespace v2viz {

// Minimal OpenGL 4.5 Core loader working uniformly across X11, Wayland, and headless EGL
// (avoids GLX-only GLEW_ERROR_NO_GLX_DISPLAY failures on Wayland and headless EGL).
using GLProcLoader = void* (*)(const char*);

bool loadGLFunctions(GLProcLoader loader);

// Function pointers used by GLRenderer & HUDRenderer
#define V2_GL_LIST(X) \
    X(PFNGLCREATESHADERPROC, glCreateShader) \
    X(PFNGLSHADERSOURCEPROC, glShaderSource) \
    X(PFNGLCOMPILESHADERPROC, glCompileShader) \
    X(PFNGLGETSHADERIVPROC, glGetShaderiv) \
    X(PFNGLGETSHADERINFOLOGPROC, glGetShaderInfoLog) \
    X(PFNGLDELETESHADERPROC, glDeleteShader) \
    X(PFNGLCREATEPROGRAMPROC, glCreateProgram) \
    X(PFNGLATTACHSHADERPROC, glAttachShader) \
    X(PFNGLLINKPROGRAMPROC, glLinkProgram) \
    X(PFNGLGETPROGRAMIVPROC, glGetProgramiv) \
    X(PFNGLGETPROGRAMINFOLOGPROC, glGetProgramInfoLog) \
    X(PFNGLDELETEPROGRAMPROC, glDeleteProgram) \
    X(PFNGLUSEPROGRAMPROC, glUseProgram) \
    X(PFNGLGETUNIFORMLOCATIONPROC, glGetUniformLocation) \
    X(PFNGLUNIFORMMATRIX4FVPROC, glUniformMatrix4fv) \
    X(PFNGLUNIFORM3FPROC, glUniform3f) \
    X(PFNGLUNIFORM2FPROC, glUniform2f) \
    X(PFNGLUNIFORM1FPROC, glUniform1f) \
    X(PFNGLUNIFORM1IPROC, glUniform1i) \
    X(PFNGLGENVERTEXARRAYSPROC, glGenVertexArrays) \
    X(PFNGLBINDVERTEXARRAYPROC, glBindVertexArray) \
    X(PFNGLDELETEVERTEXARRAYSPROC, glDeleteVertexArrays) \
    X(PFNGLGENBUFFERSPROC, glGenBuffers) \
    X(PFNGLBINDBUFFERPROC, glBindBuffer) \
    X(PFNGLBUFFERDATAPROC, glBufferData) \
    X(PFNGLDELETEBUFFERSPROC, glDeleteBuffers) \
    X(PFNGLENABLEVERTEXATTRIBARRAYPROC, glEnableVertexAttribArray) \
    X(PFNGLDISABLEVERTEXATTRIBARRAYPROC, glDisableVertexAttribArray) \
    X(PFNGLVERTEXATTRIBPOINTERPROC, glVertexAttribPointer) \
    X(PFNGLVERTEXATTRIBDIVISORPROC, glVertexAttribDivisor) \
    X(PFNGLDRAWELEMENTSINSTANCEDPROC, glDrawElementsInstanced) \
    X(PFNGLACTIVETEXTUREPROC, glActiveTexture) \
    X(PFNGLDRAWARRAYSPROC, glDrawArrays) \
    X(PFNGLVIEWPORTPROC, glViewport) \
    X(PFNGLCLEARCOLORPROC, glClearColor) \
    X(PFNGLCLEARPROC, glClear) \
    X(PFNGLENABLEPROC, glEnable) \
    X(PFNGLDISABLEPROC, glDisable) \
    X(PFNGLDEPTHFUNCPROC, glDepthFunc) \
    X(PFNGLDEPTHMASKPROC, glDepthMask) \
    X(PFNGLBLENDFUNCPROC, glBlendFunc) \
    X(PFNGLLINEWIDTHPROC, glLineWidth) \
    X(PFNGLGENTEXTURESPROC, glGenTextures) \
    X(PFNGLBINDTEXTUREPROC, glBindTexture) \
    X(PFNGLDELETETEXTURESPROC, glDeleteTextures) \
    X(PFNGLPIXELSTOREIPROC, glPixelStorei) \
    X(PFNGLTEXIMAGE2DPROC, glTexImage2D) \
    X(PFNGLTEXPARAMETERIPROC, glTexParameteri) \
    X(PFNGLREADPIXELSPROC, glReadPixels) \
    X(PFNGLFINISHPROC, glFinish)

#define V2_GL_DECL(Type, Name) extern Type p_##Name;
V2_GL_LIST(V2_GL_DECL)
#undef V2_GL_DECL

} // namespace v2viz

// Convenience macros so OpenGL calls stay standard in renderer/UI sources
#define glCreateShader             v2viz::p_glCreateShader
#define glShaderSource             v2viz::p_glShaderSource
#define glCompileShader            v2viz::p_glCompileShader
#define glGetShaderiv              v2viz::p_glGetShaderiv
#define glGetShaderInfoLog         v2viz::p_glGetShaderInfoLog
#define glDeleteShader             v2viz::p_glDeleteShader
#define glCreateProgram            v2viz::p_glCreateProgram
#define glAttachShader             v2viz::p_glAttachShader
#define glLinkProgram              v2viz::p_glLinkProgram
#define glGetProgramiv             v2viz::p_glGetProgramiv
#define glGetProgramInfoLog        v2viz::p_glGetProgramInfoLog
#define glDeleteProgram            v2viz::p_glDeleteProgram
#define glUseProgram               v2viz::p_glUseProgram
#define glGetUniformLocation       v2viz::p_glGetUniformLocation
#define glUniformMatrix4fv         v2viz::p_glUniformMatrix4fv
#define glUniform3f                v2viz::p_glUniform3f
#define glUniform2f                v2viz::p_glUniform2f
#define glUniform1f                v2viz::p_glUniform1f
#define glUniform1i                v2viz::p_glUniform1i
#define glGenVertexArrays          v2viz::p_glGenVertexArrays
#define glBindVertexArray          v2viz::p_glBindVertexArray
#define glDeleteVertexArrays       v2viz::p_glDeleteVertexArrays
#define glGenBuffers               v2viz::p_glGenBuffers
#define glBindBuffer               v2viz::p_glBindBuffer
#define glBufferData               v2viz::p_glBufferData
#define glDeleteBuffers            v2viz::p_glDeleteBuffers
#define glEnableVertexAttribArray  v2viz::p_glEnableVertexAttribArray
#define glDisableVertexAttribArray v2viz::p_glDisableVertexAttribArray
#define glVertexAttribPointer      v2viz::p_glVertexAttribPointer
#define glVertexAttribDivisor      v2viz::p_glVertexAttribDivisor
#define glDrawElementsInstanced    v2viz::p_glDrawElementsInstanced
#define glActiveTexture            v2viz::p_glActiveTexture
#define glDrawArrays               v2viz::p_glDrawArrays
#define glViewport                 v2viz::p_glViewport
#define glClearColor               v2viz::p_glClearColor
#define glClear                    v2viz::p_glClear
#define glEnable                   v2viz::p_glEnable
#define glDisable                  v2viz::p_glDisable
#define glDepthFunc                v2viz::p_glDepthFunc
#define glDepthMask                v2viz::p_glDepthMask
#define glBlendFunc                v2viz::p_glBlendFunc
#define glLineWidth                v2viz::p_glLineWidth
#define glGenTextures              v2viz::p_glGenTextures
#define glBindTexture              v2viz::p_glBindTexture
#define glDeleteTextures           v2viz::p_glDeleteTextures
#define glPixelStorei              v2viz::p_glPixelStorei
#define glTexImage2D               v2viz::p_glTexImage2D
#define glTexParameteri            v2viz::p_glTexParameteri
#define glReadPixels               v2viz::p_glReadPixels
#define glFinish                   v2viz::p_glFinish
