# WiringOP: GPIO и UART для Orange Pi

Форк [оригинального WiringOP](https://github.com/orangepi-xunlong/wiringOP),
основанного на wiringPi. Предоставляет C API для GPIO, PWM, UART, SPI, I²C и
подключаемых устройств. Исходная документация сохранена в
[README.upstream.md](README.upstream.md); лицензия — LGPL-3.0-or-later.

## Сборка

На Orange Pi с Linux нужны GCC, GNU Make и заголовки системных библиотек:

```bash
./build
# Эквивалентно:
make -j4
```

По умолчанию получаются `wiringPi/libwiringPi.a`, `devLib/libwiringPiDev.a` и
утилита `gpio/gpio`. Сборка не требует root и ничего не устанавливает.
Предупреждения `-Wall -Wextra -Wformat=2` считаются ошибками (`-Werror`).
Оптимизация: `-O3`, `-DNDEBUG`, LTO (`-flto=auto`); при нативной ARM64-сборке
на Orange Pi 5 и 5B добавляется `-mcpu=native`.

Для установки:

```bash
sudo make install
# Или установка в отдельный каталог без root:
make install DESTDIR="$PWD/stage" PREFIX=/usr/local
```

Динамическая библиотека доступна явно: `make shared` и `sudo make install-shared`.
Перед сменой вида сборки выполните `make clean`, чтобы перелинковать утилиту.
Значения в `Optimized.mk` можно переопределить, например
`make WIRINGOP_CPU_FLAGS= WIRINGOP_LTO_FLAGS=-flto=2` для переносимой сборки.
Параметры релизной сборки являются политикой этого форка.

## C API

Заголовки находятся в `wiringPi/` и `devLib/`. Для цифрового GPIO используются
`wiringPiSetup()`, `pinMode()`, `digitalRead()` и `digitalWrite()`.
Нумерация `wPi`, номера контактов разъёма и номера GPIO процессора различаются:
перед подключением оборудования сверяйте схему именно своей модели платы.
В режиме `wiringPiSetupGpio()` цифровые операции на RK3588 принимают глобальный
номер GPIO, включая банки с номерами от 64. Зарегистрированные расширительные
узлы сохраняют приоритет для своих номеров. `make check-gpio` проверяет запись,
чтение и направление на массивах памяти, без root и обращения к контактам.
На RK3588 `pinModeAlt` принимает состояние, возвращаемое `getAlt`: 0 — INPUT,
1 — OUTPUT, 2..16 — аппаратный mux 1..15. Поэтому сохранённый `getAlt` можно
передать обратно для восстановления. Низкоуровневый `orangepi_set_gpio_alt`
принимает аппаратный mux 0..15 без этого сдвига. M0/M1/M2/M3 на схеме платы
обозначают маршруты периферии, а не эти числа. Выбор mux сам по себе
не настраивает драйвер периферии или Device Tree.

```c
#include <wiringPi.h>

int main(void)
{
    if (wiringPiSetup() < 0)
        return 1;
    return 0;
}
```

При статической линковке указывайте библиотеку после объектного файла:
`cc example.c -lwiringPi -lpthread -lrt -lm -lcrypt -o example`.
Для devLib порядок: `-lwiringPiDev -lwiringPi`.

`digitalRead8(start)` и `digitalWrite8(start, value)` работают с восемью
последовательными номерами текущей схемы нумерации, младший бит — `start`.
Операции последовательные, без обещания атомарности. Совместимые PiFace setup
функции реализованы в основной библиотеке; они используют MCP23S17. Режим
`wiringPiSetupPiFace()` адресует PiFace номерами 0..15, а вариант
`wiringPiSetupPiFaceForGpioProg()` сохраняет текущую нумерацию и добавляет
расширение с базой 200. Ошибки SPI возвращаются вызывающему коду.

Программные PWM, tone и servo поддерживают номера 0..1023, включая старшие
банки RK3588. Потоки синхронизированы; один пин не может одновременно
принадлежать двум генераторам. `softServoStop()` останавливает сервоканалы.
Тайминг программных сигналов зависит от планировщика Linux и не равнозначен
аппаратному PWM. У LCD добавлены `lcdClose()` и `lcd128x64setupPins()` для
освобождения handle и явного выбора GPIO. Ожидание занятости W25Q64 ограничено.

`make check` проверяет GPIO/mux, байтовые операции, PiFace, потоки и границы
драйверов на имитациях GPIO/SPI/I²C. Это программные регрессии без root;
электрическая проверка оборудования проводится отдельно.

## UART

`wiringSerial.h` сохраняет старые `serialOpen`, `serialClose`, `serialPutchar`,
`serialPuts`, `serialPrintf`, `serialDataAvail` и `serialGetchar`.
Расширенный API добавляет:

- `serialConfigInit`, `serialOpenConfig`, `serialGetConfig`, `serialSetConfig`:
  скорость, биты данных, чётность, стоп-биты и управление потоком;
- `serialReadTimeout` / `serialWriteTimeout`: блочные операции с таймаутами;
- `serialContextOpen`, `serialContextRead`, `serialContextWrite` и отмену
  заблокированных операций из другого потока;
- произвольную скорость через termios2/BOTHER, RTS/DTR/CTS/DSR/RI/CD,
  RS-485, счётчики ошибок, эксклюзивный доступ, low-latency и обнаружение
  возможностей аппаратуры, включая RK3588/RK3588S.

Аппаратные расширения зависят от драйвера Linux: неподдерживаемая операция
возвращает ошибку, а не имитирует успешную настройку. Сначала определите
возможности через `serialGetCapabilities` / `serialGetHardwareInfo`.
UART на контактах разъёма требует подходящего Device Tree overlay.

## Python и проверка

`make check` выполняет шесть аппаратно независимых C-проверок: нумерация
GPIO, legacy API, потоки программных сигналов, LCD/OLED/flash, отменяемый
UART и АЦП ADS1115/MCP3422. Последние проверяют адресацию виртуальных
каналов, порядок байтов, знаковое расширение, ошибки I²C и ограничение
ожидания преобразования. Они не заменяют проверку электрических сигналов.

Python-привязки и высокоуровневые объекты плат находятся в отдельных пакетах
`wiringOP-python` и `pygpio`. В биндингах один общий нативный backend сохраняет
единое состояние GPIO между extension-модулями.

Upstream-изменения разделены:
[предупреждения и ошибки сборки — PR 132](https://github.com/orangepi-xunlong/wiringOP/pull/132),
[расширенный UART — PR 133](https://github.com/orangepi-xunlong/wiringOP/pull/133).
Настройки сборки по умолчанию и русский README в эти PR не включаются.
