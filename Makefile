# Standalone release build. Installation is explicit and supports staging.
DESTDIR ?= /usr
PREFIX ?= /local
include Optimized.mk

.PHONY: all static shared install install-shared check-gpio clean
all: static

static:
	$(MAKE) -C wiringPi static
	$(MAKE) -C devLib static
	$(MAKE) -C gpio INCLUDE='-I../wiringPi -I../devLib' LIBS='../devLib/libwiringPiDev.a ../wiringPi/libwiringPi.a -lpthread -lrt -lm -lcrypt'

shared:
	$(MAKE) -C wiringPi shared
	$(MAKE) -C devLib shared
	$(MAKE) -C gpio WIRINGOP_LINK_MODE=shared INCLUDE='-I../wiringPi -I../devLib' LDFLAGS='$(WIRINGOP_LINK_FLAGS) -L../wiringPi -L../devLib'

install: static
	$(MAKE) -C wiringPi install-static DESTDIR='$(DESTDIR)' PREFIX='$(PREFIX)'
	$(MAKE) -C devLib install-static DESTDIR='$(DESTDIR)' PREFIX='$(PREFIX)'
	install -d '$(DESTDIR)$(PREFIX)/bin' '$(DESTDIR)$(PREFIX)/share/man/man1'
	install -m 0755 gpio/gpio '$(DESTDIR)$(PREFIX)/bin/gpio'
	install -m 0644 gpio/gpio.1 '$(DESTDIR)$(PREFIX)/share/man/man1/gpio.1'

install-shared: shared
	$(MAKE) -C wiringPi install-shared DESTDIR='$(DESTDIR)' PREFIX='$(PREFIX)'
	$(MAKE) -C devLib install-shared DESTDIR='$(DESTDIR)' PREFIX='$(PREFIX)'

# The test uses assertions and ordinary arrays instead of mapped GPIO registers.
check-gpio:
	$(CC) -std=gnu11 $(WIRINGOP_LINK_FLAGS) $(WIRINGOP_WARNING_FLAGS) -UNDEBUG -ffunction-sections -fdata-sections -IwiringPi tests/test_gpio_numbering.c -Wl,--gc-sections -pthread -lm -o tests/test_gpio_numbering
	./tests/test_gpio_numbering

clean:
	rm -f tests/test_gpio_numbering
	$(MAKE) -C wiringPi clean
	$(MAKE) -C devLib clean
	$(MAKE) -C gpio clean
