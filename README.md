# Segmented Retail Store Network (MikroTik RouterOS / GNS3)

Практичний проєкт побудови, сегментації, захисту та діагностики мережі роздрібного магазину на базі **MikroTik RouterOS (CHR)** у середовищі **GNS3**. Архітектура реалізує розділення на чотири незалежні зони безпеки (**Бек-офіс, Торгова зона, Відеонагляд, Гостьова мережа**) із налаштуванням **Bridge, DHCP + Static Leases, локального DNS, NAT (Masquerade), Stateful Firewall (`input`/`forward`) та QoS (`Simple Queues`)** через WinBox.

## Топологія мережі

![Network Topology](images/retail-topology.png)

Мережа побудована навколо центрального маршрутизатора **MikroTik CHR (`R1-Shop-Core`)**, який підключений до провайдера (`ISP-WAN` на `ether1`) та виконує маршрутизацію й фільтрацію трафіку між чотирма підмережами `/24`:

- **Бек-офіс (`192.168.10.0/24`, `bridge-office` — `ether2`–`ether4`):** робоча станція керуючого (`Manager-PC`), ПК товарознавця (`Accountant-PC`) та сервер обліку (`SRV-Inventory`).
- **Торгова та касова зона (`192.168.20.0/24`, `ether5` → `SW-POS`):** дві каси (`POS-1`, `POS-2`), фіскальний принтер (`Printer-Fiscal`) та принтер етикеток (`Printer-Labels`).
- **Відеонагляд (`192.168.30.0/24`, `ether6` → `SW-CCTV`):** відеореєстратор (`NVR-Security`) і три IP-камери (`Cam-Hall`, `Cam-POS`, `Cam-Storage`).
- **Гостьова зона (`192.168.50.0/24`, `ether7` → `SW-Guest`):** ізольований сегмент для смартфонів відвідувачів (`Guest-Phone-1`, `Guest-Phone-2`) з обмеженням швидкості до `5 Mbps`.

## План IP-адресації

| Пристрій | Інтерфейс / Зона | IP-адреса | Маска | Шлюз (Gateway) | DNS | Призначення |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **R1-Shop-Core** | `ether1` (WAN) | DHCP Client | — | ISP | ISP | Вихід в інтернет (NAT) |
| **R1-Shop-Core** | `bridge-office` (`ether2`–`ether4`) | `192.168.10.1` | `/24` | — | — | Шлюз та DNS бек-офісу |
| **R1-Shop-Core** | `ether5` (Retail) | `192.168.20.1` | `/24` | — | — | Шлюз та DNS торгової зони |
| **R1-Shop-Core** | `ether6` (CCTV) | `192.168.30.1` | `/24` | — | — | Шлюз та DNS відеонагляду |
| **R1-Shop-Core** | `ether7` (Guest) | `192.168.50.1` | `/24` | — | — | Шлюз гостьової зони |
| **SRV-Inventory** | `bridge-office` (`ether4`) | `192.168.10.10` *(Static)* | `/24` | `192.168.10.1` | `192.168.10.1` | Сервер обліку (`inventory.shop.local`) |
| **Manager-PC** | `bridge-office` (`ether2`) | `192.168.10.20` *(Static)* | `/24` | `192.168.10.1` | `192.168.10.1` | ПК керуючого (доступ до NVR та WinBox) |
| **Accountant-PC** | `bridge-office` (`ether3`) | `192.168.10.50` *(DHCP)* | `/24` | `192.168.10.1` | `192.168.10.1` | ПК товарознавця |
| **Printer-Fiscal** | `SW-POS` (`ether5`) | `192.168.20.10` *(Static)* | `/24` | `192.168.20.1` | `192.168.20.1` | Фіскальний принтер (`fiscal.shop.local`) |
| **Printer-Labels** | `SW-POS` (`ether5`) | `192.168.20.11` *(Static)* | `/24` | `192.168.20.1` | `192.168.20.1` | Принтер етикеток (`labels.shop.local`) |
| **POS-1 / POS-2** | `SW-POS` (`ether5`) | `192.168.20.21`–`.22` *(Static)* | `/24` | `192.168.20.1` | `192.168.20.1` | Касові термінали |
| **NVR-Security** | `SW-CCTV` (`ether6`) | `192.168.30.10` *(Static)* | `/24` | `192.168.30.1` | `192.168.30.1` | Відеореєстратор (`nvr.shop.local`) |
| **Cam-Hall / POS / Storage** | `SW-CCTV` (`ether6`) | `192.168.30.21`–`.23` *(Static)* | `/24` | `192.168.30.1` | `192.168.30.1` | Камери відеонагляду |
| **Guest-Phone-1 / 2** | `SW-Guest` (`ether7`) | `192.168.50.x` *(DHCP)* | `/24` | `192.168.50.1` | `1.1.1.1`, `8.8.8.8` | Смартфони відвідувачів |

## Реалізовані налаштування

- **Сегментація та адресація:** фізична ізоляція зон по інтерфейсах (`ether5`, `ether6`, `ether7`), об'єднання портів бек-офісу в програмний міст `bridge-office` (`ether2`–`ether4`), 4 незалежних DHCP-сервери зі статичними прив'язками (`Static Leases`) для 10 критичних вузлів.
- **DNS та NAT:** налаштовано `srcnat` (`masquerade`) на `ether1`, увімкнено кешуючий DNS (`Allow Remote Requests`) із локальними статичними записами (`*.shop.local`) для внутрішніх зон; гостьова мережа отримує зовнішні DNS (`1.1.1.1`, `8.8.8.8`) напряму.
- **Політика безпеки (Stateful Firewall):**
  - *Ланцюжок `forward`:* дозволено `established/related`; гостьова зона та CCTV ізольовані від усіх внутрішніх сегментів; касова зона (`SW-POS`) має точковий доступ лише до `SRV-Inventory` (`192.168.10.10`) та інтернету; доступ до `NVR-Security` (`192.168.30.10`) дозволено виключно для `Manager-PC` (`192.168.10.20`).
  - *Ланцюжок `input`:* захист самого маршрутизатора — адміністрування (`WinBox`/`SSH`) дозволено лише з `GNS3 Host` (`ether1`) та `Manager-PC`, DNS дозволено лише внутрішнім зонам (`!ether7`), решту вхідних запитів від `Guest` і `CCTV` заблоковано.
- **Обмеження пропускної здатності (QoS):** налаштовано `Simple Queue` (`guest-zone-limit`) для підмережі `192.168.50.0/24` із лімітом `5M / 5M` (Upload/Download).

## Верифікація роботи мережі

### 1. Видача IP-адрес (DHCP Leases та `show ip`)
Усі 13 пристроїв успішно отримали коректні IP-адреси, шлюзи та DNS-налаштування відповідно до ТЗ (10 статичних прив'язок і 3 динамічні оренди).

![DHCP Leases](images/verification/dhcp-leases.png)
![VPCS Show IP](images/verification/vpcs-show-ip.png)

### 2. Перевірка міжсегментної зв'язності, DNS та ізоляції (`ping`)
Підтверджено роботу локального DNS, вихід в інтернет, точкові дозволи (`POS-1 → SRV-Inventory`, `Manager-PC → NVR-Security`) та блокування заборонених напрямків (`Accountant-PC → NVR`, `POS-1 → NVR`, `Guest → LAN/Router`, `NVR → LAN/Router`).

![VPCS Ping Verification](images/verification/vpcs-ping.png)

### 3. Перевірка правил Firewall (лічильники пакетів)
У таблиці `Filter Rules` зафіксовано спрацювання кожного правила (`accept` та `drop`) у ланцюжках `forward` і `input`.

![Firewall Filter Rules](images/verification/firewall-rules.png)

### 4. Перевірка обмеження швидкості в гостьовій зоні (Simple Queue)
Під час генерації трафіку з `Guest-Phone-1` підтверджено потрапляння пакетів у чергу `guest-zone-limit` (`192.168.50.0/24`, ліміт `5M/5M`).

![Guest Simple Queue](images/verification/guest-simple-queue.png)

## Траблшутинг (HelpDesk-тікети)

У межах проєкту змодельовано, продіагностовано та вирішено 5 типових інцидентів рівня Junior Network / System Administrator:

1. **Тікет #1:** Зупинка друку на касі (`fiscal.shop.local`) — виявлено невідповідність IP-адреси принтера (`192.168.20.100` замість `192.168.20.10`) через некоректну статичну прив'язку в `DHCP Leases`.
2. **Тікет #2:** Втрата доступу керуючого до `NVR-Security` — виявлено порушення порядку правил у Firewall (`Rule Shadowing`), переміщено правило `accept` вище за `drop`.
3. **Тікет #3:** Відсутність розв'язання доменів у гостьовій зоні — у `DHCP Networks` видавався локальний шлюз `192.168.50.1`, заблокований правилом `input`; замінено на `1.1.1.1`, `8.8.8.8`.
4. **Тікет #4:** Витік трафіку з гостьової зони до бек-офісу — виявлено помилковий `In. Interface` (`ether6` замість `ether7`) у заборонному правилі Firewall.
5. **Тікет #5:** Блокування доступу до `R1-Shop-Core` через `WinBox` — виконано позасмугове підключення (Out-of-Band через консоль) та виправлено обмеження `Available From` у `IP → Services`.

Повний покроковий звіт із командами діагностики та перевіркою рішень доступний у файлі: **[docs/troubleshooting-report.md](docs/troubleshooting-report.md)**.

## Структура репозиторію

```text
├── configs/
│   └── r1-shop-core-config.rsc
├── docs/
│   ├── technical-specification.md
│   └── troubleshooting-report.md
├── gns3/
│   └── segmented-retail-store-network.gns3
├── images/
│   ├── retail-topology.png
│   └── verification/
│       ├── dhcp-leases.png
│       ├── firewall-rules.png
│       ├── guest-simple-queue.png
│       ├── vpcs-ping.png
│       └── vpcs-show-ip.png
└── README.md
```