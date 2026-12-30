/*
 * denniz-gles-test SECONDS: a light GLES 2 load without a display, 10 small frames per second.
 * Each frame is read back and checked, so wrong rendering fails instead of only looking wrong.
 * Exit status: 0 good, 1 setup failed, 2 wrong pixels or GL error.
 */
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#define SIZE 256

static GLuint shader(GLenum type, const char *source)
{
	GLuint s = glCreateShader(type);
	GLint ok = 0;

	glShaderSource(s, 1, &source, NULL);
	glCompileShader(s);
	glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
	if (!ok) {
		puts("shader compile failed");
		exit(1);
	}
	return s;
}

static int near(int a, int b)
{
	return abs(a - b) <= 2;
}

int main(int argc, char **argv)
{
	static const EGLint config_attributes[] = {
		EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT, EGL_NONE };
	static const EGLint context_attributes[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
	static const float triangle[] = { -1, -1, 1, -1, -1, 1 };	/* lower left half */
	static unsigned char pixels[SIZE * SIZE * 4];
	const struct timespec pause = { 0, 100000000 };
	int frames = (argc > 1 ? atoi(argv[1]) : 1) * 10;
	PFNEGLGETPLATFORMDISPLAYEXTPROC get_display =
		(PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress("eglGetPlatformDisplayEXT");
	EGLDisplay display = get_display ?
		get_display(EGL_PLATFORM_SURFACELESS_MESA, EGL_DEFAULT_DISPLAY, NULL) : EGL_NO_DISPLAY;
	EGLConfig config;
	EGLContext context;
	EGLint count = 0;
	GLuint framebuffer, texture, program;
	GLint linked = 0, tint;

	if (!eglInitialize(display, NULL, NULL) || !eglBindAPI(EGL_OPENGL_ES_API) ||
	    !eglChooseConfig(display, config_attributes, &config, 1, &count) || !count) {
		puts("EGL setup failed");
		return 1;
	}
	context = eglCreateContext(display, config, EGL_NO_CONTEXT, context_attributes);
	if (!eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, context)) {
		puts("no GLES 2 context");
		return 1;
	}
	printf("renderer: %s\nversion: %s\n", glGetString(GL_RENDERER), glGetString(GL_VERSION));
	fflush(stdout);

	glGenTextures(1, &texture);
	glBindTexture(GL_TEXTURE_2D, texture);
	glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, SIZE, SIZE, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
	glGenFramebuffers(1, &framebuffer);
	glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
	glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texture, 0);
	if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) {
		puts("framebuffer incomplete");
		return 1;
	}

	program = glCreateProgram();
	glAttachShader(program, shader(GL_VERTEX_SHADER,
		"attribute vec2 p; void main() { gl_Position = vec4(p, 0.0, 1.0); }"));
	glAttachShader(program, shader(GL_FRAGMENT_SHADER,
		"precision mediump float; uniform vec4 tint; void main() { gl_FragColor = tint; }"));
	glBindAttribLocation(program, 0, "p");
	glLinkProgram(program);
	glGetProgramiv(program, GL_LINK_STATUS, &linked);
	if (!linked) {
		puts("program link failed");
		return 1;
	}
	glUseProgram(program);
	tint = glGetUniformLocation(program, "tint");
	glViewport(0, 0, SIZE, SIZE);
	glClearColor(0, 0, 1, 1);
	glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, triangle);
	glEnableVertexAttribArray(0);

	for (int i = 0; i < frames; i++) {
		int red = i % 256;
		const unsigned char *in = &pixels[(SIZE / 4 * SIZE + SIZE / 4) * 4];
		const unsigned char *out = &pixels[(SIZE * 3 / 4 * SIZE + SIZE * 3 / 4) * 4];

		glClear(GL_COLOR_BUFFER_BIT);
		glUniform4f(tint, red / 255.0f, 0.5f, 0, 1);
		glDrawArrays(GL_TRIANGLES, 0, 3);
		glReadPixels(0, 0, SIZE, SIZE, GL_RGBA, GL_UNSIGNED_BYTE, pixels);
		if (glGetError() || !near(in[0], red) || !near(in[1], 128) || !near(in[2], 0) ||
		    !near(out[0], 0) || !near(out[1], 0) || !near(out[2], 255)) {
			printf("frame %d wrong: inside %u %u %u (want %d 128 0), outside %u %u %u (want 0 0 255)\n",
			       i, in[0], in[1], in[2], red, out[0], out[1], out[2]);
			return 2;
		}
		nanosleep(&pause, NULL);
	}
	printf("%d frames correct\n", frames);
	return 0;
}
