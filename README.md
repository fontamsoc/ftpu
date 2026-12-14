<div align="center">

# FonTamSOC

**A multi-core RISC-V system-on-chip with its own RTOS, toolchain and Linux port.<br>
Small enough to read, and it runs in a simulator before you buy any hardware.**

[![ftpu-toolchain](https://github.com/fontamsoc/ftsoc/actions/workflows/release.yml/badge.svg)](https://github.com/fontamsoc/ftsoc/actions/workflows/release.yml)
[![release](https://img.shields.io/github/v/release/fontamsoc/ftsoc?label=release)](https://github.com/fontamsoc/ftsoc/releases/latest)
![ISA](https://img.shields.io/badge/ISA-RV32IMA-orange)
![boards](https://img.shields.io/badge/FPGA%20boards-5-blue)
![license](https://img.shields.io/badge/license-GPL--2.0--only-informational)

| A raytracer on 4 simulated cores | The spinning donut |
| :---: | :---: |
| <a href="https://asciinema.org/a/UIcnlQwMG7LbE2BC"><img src="https://asciinema.org/a/UIcnlQwMG7LbE2BC.svg" alt="tinyraytracer on 4 simulated cores" width="380"></a> | <a href="https://asciinema.org/a/4CVBZtxyRuiCEO0z"><img src="https://asciinema.org/a/4CVBZtxyRuiCEO0z.svg" alt="The spinning donut" width="380"></a> |

</div>

## What is this?

**FonTamSOC** is a complete computer described in SystemVerilog: CPU cores, caches, a
Wishbone bus, and the peripherals around them. **ftpu** (FonTamPU) is its CPU, and this
repository, **ftsoc**, ties the whole thing together:

- **A CPU you can follow.** `ftpu` is an RV32IMA core in about 10,000 lines: a 4-stage
  in-order pipeline with branch, jump and return prediction, instruction and data
  caches, Machine and Supervisor modes, and optional bit-manipulation (Zba/Zbb/Zbc/Zbs)
  and floating-point (Zfinx) units. Its [design notes](https://github.com/fontamsoc/hw/blob/ftpu/cpu/README.md)
  explain the decisions, not just the signals.
- **Really multi-core.** Set `CPU_COUNT=4` and you get four harts with coherent data
  caches and inter-processor interrupts.
- **An RTOS inside libc.** `#include <_os.h>` gives you preemptive SMP threads, timers,
  mutexes, semaphores and FIFOs. It is called **underLineOS**, and there is nothing to
  link or configure: it is part of the C library the toolchain ships.
- **Linux, too.** NOMMU Linux 6.18 with BusyBox boots on two of the boards,
  single or multi hart.
- **Real peripherals.** UART, USB serial, SPI, SD card, GPIO, SDRAM and DDR memory, and
  an HDMI framebuffer with audio. One of the demos is a music player that decodes FLAC
  and MP3 from a microSD card and draws a spectrum analyzer on your screen.
- **Five FPGA boards**, two of them built with a fully open-source flow.

You need none of that hardware to start.

## Try it now

No FPGA and no cross-compiler required: the simulator is [Verilator](https://www.veripool.org/verilator/),
and the sample programs come prebuilt.

**1. Get the sources**

```sh
git clone https://github.com/fontamsoc/ftsoc.git
git -C ftsoc submodule update --init --depth 1 hw
```

**2. Get the simulator.** The [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build)
is one download (about 700 MB) and also brings the FPGA tools used further down.

```sh
wget https://github.com/YosysHQ/oss-cad-suite-build/releases/download/2026-12-12/oss-cad-suite-linux-x64-20261212.tgz
sudo tar -C /opt -xf oss-cad-suite-linux-x64-20261212.tgz
export PATH="/opt/oss-cad-suite/bin:$PATH"
```

**3. Run hello world**

```sh
cd ftsoc/hw/rv32-sim
make clean sim run
cd -
```

The SoC is compiled into a simulator, boots, and prints `Hello World! 👋`.

### Now try something heavier

All of these run from `ftsoc/hw/rv32-sim`. Pick the program with `SRAM_INITFILE`, the
number of cores with `CPU_COUNT`.

| Try | Command |
| :--- | :--- |
| 16 threads computing π on 4 cores | `make clean sim run SRAM_INITFILE=apps/smp_pi/smp_pi.32.hex CPU_COUNT=4` |
| A raytracer in your terminal, on 4 cores | `make clean sim run SRAM_INITFILE=apps/tinyraytracer/tinyraytracer.32.hex CPU_COUNT=4` |
| The donut | `make clean sim run SRAM_INITFILE=apps/donut/donut.32.hex` |
| CoreMark | `make clean sim run SRAM_INITFILE=apps/coremark/rv32/coremark.32.hex CLKFREQ=1000000` |
| The RISC-V ISA tests | `make clean sim run SRAM_INITFILE=apps/isatests/isatests.32.hex` |

The π run ends like this:

```text
Calculate first 240 digits of Pi independently by 16 threads.
Pi value calculated by thread #0: 3141592653589793238462643383279502884197169399375...
...
All 16 threads executed by 4 cores in 18 ms
```

and CoreMark reports:

```text
CoreMark 1.0 : 4.092293 / GCC16.2.0 -O3 -DMULTITHREAD=16 -DUSE__OS=1 -DPERFORMANCE_RUN=1 / HEAP / 1:cores
CoreMark/MHz : 4.092293
```

There are two dozen programs under [`hw/rv32-sim/apps`](https://github.com/fontamsoc/hw/tree/ftpu/rv32-sim/apps),
from benchmarks to SMP memory-ordering stress tests.

### Look inside

Build with `sim_trace` instead of `sim` to record waveforms for GTKWave. `TRACE_BEGIN`
and `TRACE_LEN` choose the window:

```sh
cd ftsoc/hw/rv32-sim
make clean sim_trace run SRAM_INITFILE=apps/helloworld/helloworld.32.hex TRACE_BEGIN=100 TRACE_LEN=2000
gtkwave sim.fst
cd -
```

## Write your own program

**1. Install the toolchain.** A prebuilt GCC, binutils, GDB and C library is attached to
[every release](https://github.com/fontamsoc/ftsoc/releases/latest):

```sh
wget https://github.com/fontamsoc/ftsoc/releases/latest/download/ftpu-toolchain-linux-x64.tar.xz
sudo tar -xf ftpu-toolchain-linux-x64.tar.xz -C /opt/
export PATH="/opt/ftpu-toolchain/bin:$PATH"
```

<details>
<summary><b>Building the toolchain from source</b></summary>

Only needed if the prebuilt one does not suit you. It fetches the toolchain sources,
installs build prerequisites with `apt`, and installs into `/opt/ftpu-toolchain/`.

```sh
git -C ftsoc submodule update --init
sudo ln -snf /bin/bash /bin/sh   # note: makes bash the system-wide /bin/sh
mkdir ftsoc-build && cd ftsoc-build
make -f ../ftsoc/makefile clean all
cd -
```

</details>

**2. Write it.** This one starts eight threads, gives each some work, and reports which
core ran each:

```c
// ftsoc/hw/rv32-sim/apps/hello_threads/hello_threads.c
#include <stdio.h>
#include <_os.h>

#define NTHREADS 8

static uintptr_t ran_on[NTHREADS];
static uintptr_t busy;
static _SEM_DEF(done, 1, 0);

static void worker (void *arg) {
	for (volatile unsigned n = 0; n < 20000; ++n); // some work, so the threads overlap
	ran_on[(uintptr_t)arg] = _cpuid();
	if (_atomic_dec(&busy) == 1)        // the last one out wakes main()
		_sem_put(&done, _DATE_MAX);
}

void main (void) {
	_xchg(&busy, NTHREADS);
	for (uintptr_t i = 0; i < NTHREADS; ++i)
		_thread_sched(_thread_create(0, 2048, worker, (void *)i));
	_sem_get(&done, _DATE_MAX);
	for (uintptr_t i = 0; i < NTHREADS; ++i)
		printf("thread %u ran on cpu %u\n", (unsigned)i, (unsigned)ran_on[i]);
}
```

**3. Build and run it**, borrowing the hello-world makefile:

```sh
cd ftsoc/hw/rv32-sim
mkdir -p apps/hello_threads && cp apps/helloworld/makefile apps/hello_threads/
# save the program above as apps/hello_threads/hello_threads.c, then:
make -C apps/hello_threads APPNAME=hello_threads
make clean sim run SRAM_INITFILE=apps/hello_threads/hello_threads.32.hex CPU_COUNT=4
cd -
```

The whole API is in the [underLineOS reference](https://fontamsoc.github.io/underLineOS.docs/)
([Markdown copy](underLineOS.README.md)). It also covers the GDB stub (`-lgdbstub`),
which lets a host GDB debug a running program thread by thread.

## Run it on a board

| Board | FPGA | Core clock | Tools | What you get |
| :--- | :--- | :---: | :--- | :--- |
| [Tang Nano 20K](https://github.com/fontamsoc/hw/tree/ftpu/rv32-tangnano20k) | Gowin GW2AR-18 | 54 MHz | Yosys + nextpnr, or Gowin EDA | HDMI 640×480 with audio, microSD, 8 MB SDRAM, the music player |
| [OrangeCrab r0.2 85F](https://github.com/fontamsoc/hw/tree/ftpu/rv32-orangecrab0285) | Lattice ECP5-85F | 48 MHz | Yosys + nextpnr | USB console, 512 MiB DDR3, microSD, **Linux** on 1 or 2 harts |
| [Nexys A7-100T](https://github.com/fontamsoc/hw/tree/ftpu/rv32-nexysa7100) | Xilinx Artix-7 | 100 MHz | Vivado | 128 MiB DDR2, SD card, **Linux** on 1 to 4 harts |
| [Arty A7-100T](https://github.com/fontamsoc/hw/tree/ftpu/rv32-artya7100) | Xilinx Artix-7 | 100 MHz | Vivado | 256 MiB DDR3, boot from SPI flash |
| [Cmod A7-35T](https://github.com/fontamsoc/hw/tree/ftpu/rv32-cmoda735) | Xilinx Artix-7 | 96 MHz | Vivado | 512 KB SRAM, boot from SPI flash |

Each board has its own guide, with a block diagram, the memory map, every device
register, the pinout, and how to build and load. This is the Tang Nano 20K:

<p align="center">
  <img src="https://raw.githubusercontent.com/fontamsoc/hw/ftpu/rv32-tangnano20k/.README.md/block_diagram.svg" alt="Block diagram of the Tang Nano 20K SoC: the ftpu core complex with its caches on a Wishbone bus with the interrupt controller, UART, RAM, SDRAM, HDMI framebuffer, GPIOs and microSD" width="900">
</p>

The quickest boards to start with are the **OrangeCrab** and the **Tang Nano 20K**: for
each, a committed build is ready, and a new program is swapped into it without
synthesizing again.

```sh
cd ftsoc/hw/rv32-orangecrab0285/yosys
make updsram SRAM_INITFILE=../../rv32-sim/apps/coremark/rv32/coremark.32.hex
# Hold the button on the OrangeCrab while plugging it in: it enters its bootloader.
make prog
cd -
```

The Tang Nano 20K's on-chip RAM holds 32 KB, enough for hello world:

```sh
cd ftsoc/hw/rv32-tangnano20k/yosys
make updsram SRAM_INITFILE=../../rv32-sim/apps/helloworld/helloworld.32.hex
openFPGALoader -b tangnano20k tangnano20k.fs    # until power-off; make prog writes the flash
cd -
```

Plug the OrangeCrab in again, button released, once `make prog` is done. Either board then
holds its SoC in reset until the first press of its button (S1 on the Tang Nano 20K), so
open its console before pressing:

```sh
picocom -q --imap lfcrlf /dev/ttyACM0             # OrangeCrab: the USB port itself
picocom -q --imap lfcrlf -b 115200 /dev/ttyUSB1   # Tang Nano 20K: whatever node its BL616 enumerates as
```

`make clean all` rebuilds the bitstream from scratch. The Artix-7 boards are built from
their Vivado project, for example `hw/rv32-artya7100/vivado/artya7100.xpr`.

### Boot Linux

The OrangeCrab and the Nexys A7 run NOMMU Linux 6.18 with a BusyBox userland, built by
Buildroot from a kernel patch series that lives next to each board. Start with
[`rv32-orangecrab0285/linux`](https://github.com/fontamsoc/hw/tree/ftpu/rv32-orangecrab0285/linux)
or [`rv32-nexysa7100/linux`](https://github.com/fontamsoc/hw/tree/ftpu/rv32-nexysa7100/linux).

## Where everything lives

| What | Where |
| :--- | :--- |
| The CPU, `ftpu` | [`hw/cpu`](https://github.com/fontamsoc/hw/tree/ftpu/cpu) |
| Peripherals and bus | [`hw/dev`](https://github.com/fontamsoc/hw/tree/ftpu/dev), [`hw/lib`](https://github.com/fontamsoc/hw/tree/ftpu/lib) |
| Simulator and sample programs | [`hw/rv32-sim`](https://github.com/fontamsoc/hw/tree/ftpu/rv32-sim) |
| Board ports, their apps, the Linux ports | `hw/rv32-<board>` |
| Device drivers for your programs | [`sw/`](sw) in this repository |
| underLineOS and the C runtime | [`libgloss/riscv`](https://github.com/fontamsoc/newlib/tree/ftpu/libgloss/riscv) in the newlib fork (`_os.c`, `_os.h`) |
| Toolchain sources | [`sw/riscv-gnu-toolchain`](https://github.com/fontamsoc/riscv-gnu-toolchain/tree/ftpu), built by the [`makefile`](makefile) here |
| Feature demos, one per branch | `examples/<target>/<feature>` branches of [`hw`](https://github.com/fontamsoc/hw#examples) |

Every release of this repository pins a hardware revision and the toolchain revision
that goes with it, and attaches that toolchain prebuilt.

## Questions, ideas, a new board?

[Open an issue](https://github.com/fontamsoc/ftsoc/issues). Reports of what did not work
on your machine are as welcome as patches. If you want to bring up another board, the
five existing ports are there to be read as examples.

## License and credits

FonTamSOC is written by William Fonkou Tambe and released under
[GPL-2.0-only](https://github.com/fontamsoc/hw/blob/ftpu/LICENSE.txt).

It stands on other people's work: [LiteDRAM](https://github.com/enjoy-digital/litedram)
for the DDR controllers, the [ultraembedded](https://github.com/ultraembedded) USB, SDRAM
and DVI cores, [CoreMark](https://github.com/eembc/coremark), [FatFs](http://elm-chan.org/fsw/ff/),
FFmpeg, and the demo programs of Andy Sloane, Dmitry Sokolov and Bruno Levy.
