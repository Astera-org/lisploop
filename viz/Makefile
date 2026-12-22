CXX      := g++
CXXFLAGS := -std=c++20 -O2 -Wall -Wextra -Wno-unused-parameter $(shell pkg-config --cflags glfw3 freetype2 egl x11)
LDFLAGS  := $(shell pkg-config --libs glfw3 gl egl freetype2 x11) -lpng -lm
SBCL     ?= sbcl

SRCS := src/main.cpp src/dpi_probe.cpp src/gl_loader.cpp src/trace.cpp src/layout.cpp src/gl_renderer.cpp src/ui.cpp src/live_client.cpp
HDRS := src/dpi_probe.hpp src/gl_loader.hpp src/math3d.hpp src/json_mini.hpp src/trace.hpp src/layout.hpp src/gl_renderer.hpp src/ui.hpp src/live_client.hpp
BIN  := v2viz

.PHONY: all traces server run clean

all: $(BIN)

$(BIN): $(SRCS) $(HDRS)
	$(CXX) $(CXXFLAGS) $(SRCS) -o $(BIN) $(LDFLAGS)

traces:
	$(SBCL) --noinform --dynamic-space-size 8000 --script record_traces.lisp presets

server:
	$(SBCL) --noinform --dynamic-space-size 8000 --script record_traces.lisp server port=7420

run: $(BIN)
	./$(BIN)

clean:
	rm -f $(BIN)
