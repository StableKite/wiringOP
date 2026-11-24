/* Exercise the actual dispatch and MMIO code using ordinary memory only. */
#include <assert.h>
#include <stdint.h>
#include <string.h>
#include "../wiringPi/wiringPi.c"

static uint32_t bank1[BLOCK_SIZE / sizeof(uint32_t)];
static uint32_t clocks[BLOCK_SIZE / sizeof(uint32_t)];
static uint32_t bank4[BLOCK_SIZE / sizeof(uint32_t)];
static uint32_t ioc[BLOCK_SIZE / sizeof(uint32_t)];
static int extension_value;

static void extension_write(struct wiringPiNodeStruct *node, int pin, int value)
{
  assert(node != NULL && pin == 131);
  extension_value = value;
}

static void check_write(int numbering, int pin)
{
  wiringPiMode = numbering;
  bank1[0] = 0x20;
  digitalWrite(pin, HIGH);
  assert((bank1[0] & 0xffffU) == 0x28U);
  digitalWrite(pin, LOW);
  assert((bank1[0] & 0xffffU) == 0x20U);
}

int main(void)
{
  int descriptors[2];
  char output[4];
  OrangePiModel = PI_MODEL_5B;
  ORANGEPI_PIN_MASK = ORANGEPI_PIN_MASK_5B;
  pinToGpio = pinToGpio_5B;
  physToGpio = physToGpio_5B;
  rk3588_soc_info_t.gpio1_base = bank1;
  rk3588_soc_info_t.cur_base = clocks;
  rk3588_soc_info_t.gpio4_base = bank4;
  rk3588_soc_info_t.bus_ioc_base = ioc;
  gpio = bank1;
  wiringPiSetuped = TRUE;

  check_write(WPI_MODE_PINS, 15);
  check_write(WPI_MODE_PHYS, 26);
  check_write(WPI_MODE_GPIO, 35);

  /* 5B omits the PowerKey contact: its wPi numbers differ from the 5. */
  assert(physToGpio_5B[22] == -1);
  OrangePiModel = PI_MODEL_5;
  ORANGEPI_PIN_MASK = ORANGEPI_PIN_MASK_5;
  pinToGpio = pinToGpio_5;
  physToGpio = physToGpio_5;
  check_write(WPI_MODE_PINS, 16);
  check_write(WPI_MODE_PHYS, 26);
  check_write(WPI_MODE_GPIO, 35);

  /* Bank 4 must not be mistaken for a numbered extension device. */
  wiringPiMode = WPI_MODE_GPIO;
  bank4[0] = 0x20;
  digitalWrite(131, HIGH);
  assert((bank4[0] & 0xffffU) == 0x28U);
  digitalWrite(131, LOW);
  assert((bank4[0] & 0xffffU) == 0x20U);
  bank4[RK3588_GPIO_EXT_PORT_OFFSET / 4] = 8;
  assert(digitalRead(131) == HIGH);
  bank4[RK3588_GPIO_EXT_PORT_OFFSET / 4] = 0;
  assert(digitalRead(131) == LOW);
  pinMode(131, OUTPUT);
  assert((bank4[RK3588_GPIO_SWPORT_DDR_L_OFFSET / 4] & 8U) == 8U);
  pinMode(131, INPUT);
  assert((bank4[RK3588_GPIO_SWPORT_DDR_L_OFFSET / 4] & 8U) == 0U);

  /* An explicitly registered extension retains priority on overlapping IDs. */
  struct wiringPiNodeStruct extension = {0};
  extension.pinBase = extension.pinMax = 131;
  extension.digitalWrite = extension_write;
  wiringPiNodes = &extension;
  digitalWrite(131, HIGH);
  assert(extension_value == HIGH);
  assert((bank4[0] & 0xffffU) == 0x20U);
  wiringPiNodes = NULL;

  wiringPiMode = WPI_MODE_UNINITIALISED;
  bank1[0] = 0x20;
  digitalWrite(35, HIGH);
  assert(bank1[0] == 0x20);

  assert(pipe(descriptors) == 0);
  sysFds[35] = descriptors[1];
  wiringPiMode = WPI_MODE_GPIO_SYS;
  digitalWrite(35, LOW);
  digitalWrite(35, HIGH);
  assert(read(descriptors[0], output, sizeof(output)) == 4);
  assert(memcmp(output, "0\n1\n", 4) == 0);
  close(descriptors[0]);
  close(descriptors[1]);
  puts("WIRINGOP_GPIO_NUMBERING_OK");
  return 0;
}
