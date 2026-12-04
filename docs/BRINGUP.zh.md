# 上电步骤（未验证）

> 这份文档是给第一次上真机的人看的。**它没有被执行过。**

## 一、准备

```text
树莓派 3B
SD 卡（8 GB 以上）
USB-TTL 串口线（3.3V）
5V/2.5A 电源
```

## 二、做卡

```bash
make BOARD=rpi3 all
./tools/prepare_sdcard.sh
```

产物：`build/rpi3/sdcard.img`。

写入：

```bash
# Linux
sudo dd if=build/rpi3/sdcard.img of=/dev/sdX bs=4M status=progress
# Windows：用 Raspberry Pi Imager 选 "Use custom"
```

## 三、接线

```text
树莓派 GPIO14 (TXD)  →  USB-TTL RXD
树莓派 GPIO15 (RXD)  →  USB-TTL TXD
树莓派 GND           →  USB-TTL GND
```

**不要接 3.3V 或 5V 到串口线的电源脚。**

串口参数：

```text
115200 8N1，无流控
```

## 四、上电后应该看到

```text
SparkOS V2 [rpi3]
vectors ok
EL=1
...
S0 done
SparkOS V2
V1 JUDGE A=1 N=2 GAP=2 CLOSED=1
S4-X REAFF=1 CYCLE=1 C=1 W=1 D=45,30 PRED=1/1 P1=1 P2=0
V1 done
```

## 五、看不到输出时依次查

```text
1  串口线接反了吗（TXD/RXD 交叉）
2  波特率是不是 115200
3  SD 卡里有没有 config.txt、kernel8.img、start.elf、bootcode.bin
4  电源够不够（欠压会反复重启）
5  换成 QEMU 验证镜像本身：
       make BOARD=rpi3 all
       qemu-system-aarch64 -M raspi3b -m 1024 -nographic -kernel build/rpi3/sparkos.elf
```

**QEMU 里能出这段输出、真机不能，说明问题在启动链，不在内核逻辑。**

## 五之二、接上硬件后检验会真的发生

`test_prop` 不是记账，它会：

```text
1  通过执行器发命令（挡路检验：前进；其余：站着）
2  通过传感器读回数据（每拍 12 字节）
3  用相邻两帧的有符号差算"动没动"
4  把观察值写进变量，并作为关闭 P2 的理由
```

**没有硬件时，pattern 驱动提供数据，整条链路已经跑通。**

**接上摄像头与电机后，同一段代码会真的去看、真的去动。**

要接的两样：

```text
传感器表加一个 "csi"：read 里抓一帧 16×12 灰度，编码成 12 字节单元
执行器表加一个 "track"：write 里把命令拆成左右 PWM
```

## 六、已知风险

```text
没有在真机上跑过
没有验证过 cache / MMU 配置在真机上的行为
没有验证过固件版本兼容性
串口时钟依赖板级常量，错一个数就是乱码
```

**出了任何问题，把串口原始输出（包括乱码）发出来，乱码本身也是信息。**
