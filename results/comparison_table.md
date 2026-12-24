# Resource / timing comparison — dense QICK path + DDC + programmable MF

## Algorithm-only @ 300 MHz (deep pipe)

| Variant | ALMs | Registers | DSP | Fmax | Rest. | @300 MHz |
|---------|-----:|----------:|----:|-----:|------:|:--------:|
| **A** | 15,880 | 18,057 | **185** | 286.3 | 256.2 | No (−0.16) |
| **B** | **12,527** | 13,337 | **98** | 250.6 | 250.6 | **Yes (+0.01)** |
| **C** | 13,089 | **10,844** | **29** | **281.1** | 281.1 | No (−0.22) |

## Board SOFs

| Variant | ALMs | DSP | Fabric Fmax | Timing |
|---------|-----:|----:|------------:|--------|
| **A** | 16,906 | **184** | 160.6 MHz | Pass @100 (+3.772) |
| **B** | 13,647 | **98** | 206.2 MHz | Pass @200 (+0.150) |
| **C** | 13,343 | **29** | 213.6 MHz | Pass @200 (+0.319) |

## Silicon (VEC_LEN=64)

| Variant | Throughput | SNR p32 | SNR p16 |
|---------|------------:|--------:|--------:|
| **A** | 4.44 Mbeat/s | ref | ref |
| **B** | 8.83 Mbeat/s | −0.59 dB | −1.22 dB |
| **C** | 8.83 Mbeat/s | +3.39 dB | +3.83 dB |

## Power (Low confidence)

| | A | B | C |
|--|--:|--:|--:|
| Algo tot | 2.338 W | **2.018 W** | 2.054 W |
| Board tot | **1.795 W** | 1.910 W | 1.862 W |
