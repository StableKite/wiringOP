# Standalone release build. Installation is explicit and supports staging.
DESTDIR ?= /usr
PREFIX ?= /local
include Optimized.mk

.PHONY: all static shared install install-shared check check-gpio clean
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

# Tests use assertions, memory register models and fake SPI/GPIO, never hardware.
TEST_BUILD_DIR ?= .test-build
TEST_CFLAGS = -std=gnu11 -D_GNU_SOURCE -D_DEFAULT_SOURCE $(WIRINGOP_LINK_FLAGS) $(WIRINGOP_WARNING_FLAGS) -UNDEBUG -ffunction-sections -fdata-sections -IwiringPi -IdevLib
TEST_LDFLAGS = -Wl,--gc-sections -pthread -lm
check-gpio:
	mkdir -p $(TEST_BUILD_DIR)
	$(CC) $(TEST_CFLAGS) tests/test_gpio_numbering.c $(TEST_LDFLAGS) -o $(TEST_BUILD_DIR)/test_gpio_numbering
	$(TEST_BUILD_DIR)/test_gpio_numbering

check: check-gpio
	$(CC) $(TEST_CFLAGS) tests/test_legacy_api.c $(TEST_LDFLAGS) -o $(TEST_BUILD_DIR)/test_legacy_api
	$(TEST_BUILD_DIR)/test_legacy_api
	$(CC) $(TEST_CFLAGS) tests/test_soft_signals.c wiringPi/softPwm.c wiringPi/softTone.c wiringPi/softServo.c $(TEST_LDFLAGS) -Wl,--wrap=pthread_create -o $(TEST_BUILD_DIR)/test_soft_signals
	$(TEST_BUILD_DIR)/test_soft_signals
	$(CC) $(TEST_CFLAGS) tests/test_peripheral_drivers.c wiringPi/oled.c wiringPi/w25q64.c wiringPi/sr595.c devLib/lcd.c devLib/lcd128x64.c $(TEST_LDFLAGS) -Wl,--wrap=write -Wl,--wrap=close -o $(TEST_BUILD_DIR)/test_peripheral_drivers
	$(TEST_BUILD_DIR)/test_peripheral_drivers
	$(CC) $(TEST_CFLAGS) tests/test_uart_some.c wiringPi/wiringSerial.c $(TEST_LDFLAGS) -o $(TEST_BUILD_DIR)/test_uart_some
	$(TEST_BUILD_DIR)/test_uart_some
	$(CC) $(TEST_CFLAGS) tests/test_adc_drivers.c wiringPi/ads1115.c wiringPi/mcp3422.c $(TEST_LDFLAGS) -Wl,--wrap=read -Wl,--wrap=clock_gettime -o $(TEST_BUILD_DIR)/test_adc_drivers
	$(TEST_BUILD_DIR)/test_adc_drivers

clean:
	rm -f tests/test_gpio_numbering
	rm -f $(TEST_BUILD_DIR)/test_gpio_numbering $(TEST_BUILD_DIR)/test_legacy_api $(TEST_BUILD_DIR)/test_soft_signals $(TEST_BUILD_DIR)/test_peripheral_drivers
	rm -f $(TEST_BUILD_DIR)/test_uart_some
	rm -f $(TEST_BUILD_DIR)/test_adc_drivers
	$(MAKE) -C wiringPi clean
	$(MAKE) -C devLib clean
	$(MAKE) -C gpio clean
