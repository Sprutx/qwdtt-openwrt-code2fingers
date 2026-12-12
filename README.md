# qWDTT for OpenWrt

[![Release](https://img.shields.io/github/v/release/Sprutx/qwdtt-openwrt-code2fingers)](https://github.com/Sprutx/qwdtt-openwrt-code2fingers/releases/latest)
[![Release date](https://img.shields.io/github/release-date/Sprutx/qwdtt-openwrt-code2fingers)](https://github.com/Sprutx/qwdtt-openwrt-code2fingers/releases/latest)

<!-- fork-install -->
**Это форк** [code2fingers/qwdtt-openwrt](https://github.com/code2fingers/qwdtt-openwrt)
v1.5.0. VK Teams (гость VK Teams, без хеша звонка и cookies VK) с 1.5.0 есть и в
основном проекте ([PR #26](https://github.com/code2fingers/qwdtt-openwrt/pull/26),
[#27](https://github.com/code2fingers/qwdtt-openwrt/pull/27)). Форк добавляет к нему:

- **Обход**: сети из `/etc/qwdtt-bypass.txt` идут мимо туннеля, через обычный интернет.
  Пакет кладёт туда список по умолчанию, и он работает сразу.
- **`qwdtt-failover`**: поднимает туннель, когда интернета нет, а VK отвечает,
  и опускает, когда интернет вернулся.
- **Пароль в LuCI**: туннель, перенесённый из старого JSON-конфига (`config_file`),
  сохраняется без ввода пароля - клиент берёт его из файла.

### Установка с нуля

Нужно: роутер с OpenWrt 25.12 (`apk`) или 24.10 (`opkg`) и интернетом; сервер qWDTT
и ссылка профиля `qwdtt://…` от его владельца (приложение qWDTT, вкладка «Админ»).

1. **Установить** на роутере одной командой (OpenWrt 25.12 и 24.10):

   ```sh
   sh <(wget -O - https://raw.githubusercontent.com/Sprutx/qwdtt-openwrt-code2fingers/main/install.sh)
   ```

   Скрипт ставит ключ и подписанный [feed форка](https://sprutx.github.io/qwdtt-openwrt-code2fingers/),
   затем `qwdtt-client`, `luci-proto-qwdtt` и русский перевод LuCI (`-en` - без перевода).
   qWDTT из основного проекта или пакеты, поставленные файлами, скрипт переводит на
   feed форка; настройки остаются. Обновление - `apk upgrade` (`opkg upgrade`), кнопка
   Upgrade в LuCI или повторный запуск скрипта. Скрипт (`apk add --upgrade`) обновляет
   и пакеты OpenWrt, от которых зависит qWDTT (`luci-base`, `ucode`, `zlib`);
   `luci-base` может положить `/etc/config/luci.apk-new`, свой `/etc/config/luci` не меняет.

   Без скрипта - файлами с [Releases](https://github.com/Sprutx/qwdtt-openwrt-code2fingers/releases/latest):
   скачать на компьютере `qwdtt-client-…-<arch>.apk` (архитектура -
   `. /etc/openwrt_release; echo $DISTRIB_ARCH`), `luci-proto-qwdtt-….apk` и
   `luci-i18n-qwdtt-ru-….apk` (для 24.10 - такие же `.ipk`), скопировать на роутер
   `scp -O *.apk root@192.168.1.1:/tmp/` и поставить:

   ```sh
   apk update && apk add --allow-untrusted /tmp/*.apk     # 25.12
   opkg update && opkg install /tmp/*.ipk                 # 24.10
   ```

   Файлы качать на компьютере: в проверках (Mi Router 3 Pro, контейнер OpenWrt) `wget`
   роутера (`uclient-fetch`) не соединялся с `github.com` (`Connection timed out`),
   а `raw.githubusercontent.com` и feed открывались. Пакеты из файлов `apk upgrade` не обновляет - их переводит на feed скрипт.

2. **Создать туннель** в LuCI: Сеть -> Интерфейсы -> Добавить новый интерфейс, имя
   `qwdtt0`, протокол qWDTT. На вкладке qWDTT: вставить ссылку в «qWDTT-ссылка» и
   нажать «Импорт из ссылки», «Идентификатор устройства» - любое имя, своё у каждого
   роутера, «Доступ к VK» - «VK Teams» (по умолчанию). Сохранить, затем «Сохранить и применить».
   То же через SSH:

   ```sh
   uci set network.qwdtt0=interface
   uci set network.qwdtt0.proto='qwdtt'
   uci set network.qwdtt0.ip4table='51820'
   uci set network.qwdtt0.peer_host='АДРЕС_СЕРВЕРА'
   uci set network.qwdtt0.password='ПАРОЛЬ'
   uci set network.qwdtt0.device_id='router1'
   uci set network.qwdtt0_rule=rule
   uci set network.qwdtt0_rule.in='lan'
   uci set network.qwdtt0_rule.lookup='51820'
   uci set network.qwdtt0_rule.priority='9999'
   uci commit network && /etc/init.d/network reload
   ```

   **Порт сервера не задавать**: для RAW по умолчанию 56003. Ссылки из вкладки «Админ»
   приложения qWDTT 1.5.1 ставят в адрес порт 56002 - это порт admin API, а не туннеля
   (ошибка приложения, [issue #54](https://github.com/SpaceNeuroX/proxy-turn-vk-android/issues/54)).
   Импорт в LuCI этот порт не берёт. В приложении на телефоне после импорта такой
   ссылки уберите `:56002` из адреса профиля или поставьте 56000: иначе в «Профилях»
   не видно устройств, а режим DTLS + WireGuard не подключается.

3. **Проверить**: Состояние -> qWDTT - туннель подключён, «Активных воркеров» 9 из 9.
   С компьютера в LAN сайт проверки адреса (например, `ifconfig.me`) показывает адрес
   сервера. Журнал: `logread -e qwdtt`.
4. **По желанию - туннель только при ограничениях.** Обычный интернет идёт напрямую,
   туннель поднимается сам, когда действуют ограничения:

   ```sh
   uci set network.qwdtt0.auto='0' && uci commit network
   uci set qwdtt-failover.main.enabled='1' && uci commit qwdtt-failover
   /etc/init.d/qwdtt-failover restart
   ```

Обход меняется в `/etc/qwdtt-bypass.txt` (IPv4-адрес или CIDR в строке), затем
`ifup qwdtt0`; пустой файл - всё через туннель. Обновление пакета правки не затирает.
Проверено на Xiaomi Mi Router 3 Pro (`mipsel_24kc`, OpenWrt 25.12): установка 1.5.0_p1
поверх 1.4.0_p2, VK Teams, обход по умолчанию, `qwdtt-failover` (подъём, повторный подъём,
возврат), форма LuCI; в 1.5.0_p2 - поле «Пароль» для туннеля с `config_file`.
`install.sh` проверен в контейнерах OpenWrt x86_64 (25.12.4 и 24.10.8): установка
с нуля, поверх основного проекта 1.5.0, поверх пакетов из файлов, повторный запуск;
на Mi Router 3 Pro - переход с пакетов 1.5.0_p2 из файлов на feed форка.
Ограничения: `qwdtt-failover` на Mi Router 3 Pro (1.5.0_p2) увидел их признаки
(1.1.1.1, Firefox и Google не открывались, `api.vk.com` отвечал), поднял туннель, и VK Teams
нёс LAN несколько часов; после перезапуска сети `qwdtt-failover` поднял туннель снова.
Самая длинная сессия - 6 ч 46 мин; ограничения видны только по этим признакам.
<!-- /fork-install -->

---

## Описание основного проекта

Остальное описание ниже - из основного проекта; адреса feed, ключей и `install.sh`
в нём заменены на форк. Feed и `install.sh` основного проекта ставят версию без
этих добавлений.

qWDTT-клиент для роутеров OpenWrt с возможностью настройки через
UCI и веб-интерфейс LuCI, а также с отдельной страницей LuCI для
отслеживания состояния туннелей qWDTT.
Клиент поддерживает два режима работы - **RAW** и **WireGuard**.

Репозиторий также содержит обновляемый
[feed пакетов OpenWrt](https://sprutx.github.io/qwdtt-openwrt-code2fingers/)
для удобной установки и обновления.

[SpaceNeuroX/qwdtt-openwrt](https://github.com/SpaceNeuroX/qwdtt-openwrt) -
исходный проект клиента qWDTT для OpenWrt, на основе которого создан этот
проект.

## Интерфейс LuCI

<table>
<tr>
<td align="center" valign="top"><b>Страница статуса и проверки интерфейсов qWDTT</b><br>
<a href="https://github.com/user-attachments/assets/b3a04c96-cdb1-4baa-9bce-a3b16e31e505"><img width="240" alt="Страница статуса qWDTT" src="https://github.com/user-attachments/assets/b3a04c96-cdb1-4baa-9bce-a3b16e31e505" /></a></td>
<td align="center" valign="top"><b>Добавление интерфейса qWDTT</b><br>
<a href="https://github.com/user-attachments/assets/1442beef-f532-46bf-8cd0-1b1cd3847a23"><img width="240" alt="Добавление интерфейса qWDTT" src="https://github.com/user-attachments/assets/1442beef-f532-46bf-8cd0-1b1cd3847a23" /></a></td>
<td align="center" valign="top"><b>Настройка интерфейса qWDTT</b><br>
<a href="https://github.com/user-attachments/assets/3fc62867-46c5-46c9-bc76-e1f07e039664"><img width="240" alt="Настройка интерфейса qWDTT" src="https://github.com/user-attachments/assets/3fc62867-46c5-46c9-bc76-e1f07e039664" /></a></td>
</tr>
</table>

## Требования

- Роутер с OpenWrt 24.10 или 25.12.
- Свободное место на флеш-памяти: 7-9 МБ в зависимости от типа памяти
  роутера, на x86 - около 15 МБ.
- Настроенный сервер qWDTT с включенным слушателем нужного режима: **RAW**
  (обычно UDP-порт 56003) или основным для **WireGuard** (обычно 56000).
- Данные подключения: адрес сервера и пароль. Хеш звонка VK нужен только
  для доступа через ссылки на звонки VK.

## Быстрый старт

Выполнить на роутере по SSH:

```sh
sh <(wget -O - https://raw.githubusercontent.com/Sprutx/qwdtt-openwrt-code2fingers/main/install.sh)
```

Альтернативный вариант без установки пакета с русским переводом `luci-i18n-qwdtt-ru`:

```sh
sh <(wget -O - https://raw.githubusercontent.com/Sprutx/qwdtt-openwrt-code2fingers/main/install.sh) -en
```

Скрипт определяет менеджер пакетов, добавляет feed и его ключ, устанавливает пакеты
`qwdtt-client`, `luci-proto-qwdtt` и пакет с русским переводом `luci-i18n-qwdtt-ru`.

Дальше - раздел [Настройка](#настройка).

## Возможности

- Два режима: **RAW** - интерфейс сам является туннелем и получает адрес от
  сервера; **WireGuard** - интерфейс только ретранслирует локальный UDP-порт
  до WireGuard на сервере.
- Поддержка нескольких туннелей одновременно, в том числе к разным серверам.
- Настройка через LuCI на странице Network -> Interfaces.
- Страница состояния с возможностью проверки туннелей.

## Установка и обновление

Пакеты раздаются через подписанный
[feed](https://sprutx.github.io/qwdtt-openwrt-code2fingers/): роутер проверяет
подпись индекса при обновлении списков пакетов. Подробно о feed, архитектурах
и ключах - [docs/custom-feed.md](docs/custom-feed.md). Сами пакеты лежат
также на странице [Releases](../../releases/latest).

Способы установки:

1. **Одной командой** по SSH - см. [Быстрый старт](#быстрый-старт).
2. **Вручную через менеджер пакетов**: добавить feed и его ключ, затем
   `opkg install` или `apk add` - см. [docs/custom-feed.md](docs/custom-feed.md).
3. **Через LuCI, без SSH**:
   1. В System -> Administration -> Repo Public Keys вставить адрес ключа и
      нажать Add key:
      - 25.12: `https://sprutx.github.io/qwdtt-openwrt-code2fingers/qwdtt-sprutx.pem`
      - 24.10: `https://sprutx.github.io/qwdtt-openwrt-code2fingers/3acbbdd23d46a006`
   2. В System -> Software -> Configuration добавить строку feed для своей
      архитектуры (адреса - на [странице feed](https://sprutx.github.io/qwdtt-openwrt-code2fingers/))
      и нажать Update lists.
   3. Установить `qwdtt-client`, `luci-proto-qwdtt` и `luci-i18n-qwdtt-ru`.

**Обновление.** Новые версии приходят через тот же feed: кнопкой Upgrade в
System -> Software, повторным запуском `install.sh` или командой

```sh
opkg update && opkg upgrade qwdtt-client luci-proto-qwdtt luci-i18n-qwdtt-ru   # 24.10
apk update && apk upgrade qwdtt-client luci-proto-qwdtt luci-i18n-qwdtt-ru     # 25.12
```

Настройки туннелей хранятся в стандартном файле `/etc/config/network` и при обновлении
сохраняются. Туннели после обновления перезапускаются автоматически.

**Удаление.**

```sh
opkg remove luci-i18n-qwdtt-ru luci-proto-qwdtt qwdtt-client   # 24.10
apk del luci-i18n-qwdtt-ru luci-proto-qwdtt qwdtt-client       # 25.12
```

Интерфейсы туннелей в `/etc/config/network` при этом остаются. Если туннель работал
в режиме WireGuard, перед удалением удалить интерфейс `qwdtt0_wg` и его правило
`qwdtt0_wg_rule`.

## Настройка

Предполагается, что сервер qWDTT на VPS уже настроен.

Для подключения нужны несколько параметров. Их также можно взять
из ссылки `wdtt://` или `qwdtt://`:

| Параметр | В ссылке `wdtt://` | В ссылке `qwdtt://` |
| --- | --- | --- |
| Адрес сервера | `add` | хост в `peer` |
| Порт сервера | `dtls` (для WireGuard) | порт в `peer` |
| Пароль | `id` | `pass` |
| Хеш звонка VK | - | `hashes` |
| Идентификатор устройства | `did`, если есть | - |
| Локальный порт (WireGuard) | `lp` | `port` |

Доступ к VK по умолчанию - через VK Teams: клиент сам создает звонки как
гость, хеш не нужен. Для доступа через ссылки на звонки VK туннелю нужны
`vk_auth` и хотя бы один хеш:

```sh
uci set network.qwdtt0.vk_auth='anonymous'
uci add_list network.qwdtt0.hash='ХЕШ_ЗВОНКА'
```

Дальнейшая настройка зависит от выбранного режима: **RAW** или **WireGuard**.

<details>
<summary><b>RAW</b></summary>

**Через LuCI**

1. Network -> Interfaces -> Add new interface, протокол qWDTT, имя `qwdtt0`.
2. На вкладке qWDTT выбрать режим RAW и заполнить адрес сервера,
   идентификатор устройства и пароль. Для доступа «Ссылки на звонки VK»
   добавить и хеши: по одному кнопкой «+»; можно вставить и ссылку на звонок.
3. Галочка «Маршрутизировать трафик LAN-клиентов в этот туннель» уже включена,
   свободная таблица маршрутизации подставлена сама.
4. Save & Apply.

**Через UCI**

```sh
uci set network.qwdtt0=interface
uci set network.qwdtt0.proto='qwdtt'
uci set network.qwdtt0.ip4table='51820'
uci set network.qwdtt0.peer_host='IP_АДРЕС_СЕРВЕРА'
uci set network.qwdtt0.device_id='ИДЕНТИФИКАТОР_УСТРОЙСТВА'
uci set network.qwdtt0.password='ПАРОЛЬ'

uci set network.qwdtt0_rule=rule
uci set network.qwdtt0_rule.in='lan'
uci set network.qwdtt0_rule.lookup='51820'
uci set network.qwdtt0_rule.priority='9999'

uci commit network
ifup qwdtt0
```

Своя таблица (`ip4table`) обязательна: маршрут по умолчанию через туннель в
основной таблице увел бы в него и трафик самого клиента к VK.

</details>

<details>
<summary><b>WireGuard</b></summary>

В этом режиме интерфейс qWDTT ничего не везет сам: он ретранслирует локальный
порт до WireGuard на сервере. Трафик несет обычный интерфейс WireGuard,
направленный на `127.0.0.1` и этот порт.

**Через LuCI**

1. Создать интерфейс qWDTT, как для RAW, но выбрать режим WireGuard. Порт
   сервера по умолчанию 56000, «Порт локальной точки подключения» - 9000, у
   каждого туннеля свой. Save & Apply.
2. Скопировать содержимое `/var/run/qwdtt/qwdtt0.wg` (для этого нужен SSH).
3. Network -> Interfaces -> Add new interface, протокол WireGuard, имя
   `qwdtt0_wg` - имя туннеля с `_wg`: так интерфейс окажется в списке сразу
   под туннелем и сам попадет в зону межсетевого экрана `qwdtt`. На вкладке
   General Settings нажать Import configuration -> Load configuration и
   вставить скопированное: ключи, адрес и узел заполнятся сами.
4. На вкладке Advanced Settings задать Override IPv4 routing table,
   например `51821`. У узла включить Route Allowed IPs.
5. В Network -> Firewall -> NAT Rules добавить правило: Outbound zone
   `qwdtt`, Outbound device `qwdtt0_wg`, Action MASQUERADE.
6. В Network -> Routing -> IPv4 Rules добавить правило: Incoming interface
   `lan`, Table `51821`. Save & Apply.

**Через UCI**

```sh
uci set network.qwdtt0=interface
uci set network.qwdtt0.proto='qwdtt'
uci set network.qwdtt0.mode='wireguard'
uci set network.qwdtt0.listen_port='9000'
uci set network.qwdtt0.peer_host='IP_АДРЕС_СЕРВЕРА'
uci set network.qwdtt0.device_id='ИДЕНТИФИКАТОР_УСТРОЙСТВА'
uci set network.qwdtt0.password='ПАРОЛЬ'
uci commit network
ifup qwdtt0
```

Когда появится `/var/run/qwdtt/qwdtt0.wg`, перенести значения из него в
интерфейс WireGuard:

```sh
uci set network.qwdtt0_wg=interface
uci set network.qwdtt0_wg.proto='wireguard'
uci set network.qwdtt0_wg.private_key='PrivateKey_ИЗ_ФАЙЛА'
uci add_list network.qwdtt0_wg.addresses='Address_ИЗ_ФАЙЛА'
uci set network.qwdtt0_wg.mtu='1280'
uci set network.qwdtt0_wg.ip4table='51821'

uci set network.qwdtt0_wg_peer=wireguard_qwdtt0_wg
uci set network.qwdtt0_wg_peer.public_key='PublicKey_ИЗ_ФАЙЛА'
uci set network.qwdtt0_wg_peer.endpoint_host='127.0.0.1'
uci set network.qwdtt0_wg_peer.endpoint_port='9000'
uci set network.qwdtt0_wg_peer.persistent_keepalive='25'
uci add_list network.qwdtt0_wg_peer.allowed_ips='0.0.0.0/0'
uci set network.qwdtt0_wg_peer.route_allowed_ips='1'

uci set network.qwdtt0_wg_rule=rule
uci set network.qwdtt0_wg_rule.in='lan'
uci set network.qwdtt0_wg_rule.lookup='51821'
uci set network.qwdtt0_wg_rule.priority='9998'

uci set firewall.qwdtt0_wg_nat=nat
uci set firewall.qwdtt0_wg_nat.name='qwdtt0_wg-masq'
uci set firewall.qwdtt0_wg_nat.family='ipv4'
uci set firewall.qwdtt0_wg_nat.src='qwdtt'
uci set firewall.qwdtt0_wg_nat.device='qwdtt0_wg'
uci set firewall.qwdtt0_wg_nat.target='MASQUERADE'

uci commit network
uci commit firewall
/etc/init.d/firewall reload
ifup qwdtt0_wg
```

</details>

## Проверка

- **Страница состояния** - Status -> qWDTT: сервер,
  идентификатор устройства, сколько сессий работает, адрес и счетчики.
  Блок «Проверка туннеля» пингует адрес через сам туннель, а туннель в режиме
  WireGuard - через его интерфейс WireGuard.
- **Ошибки** - если туннель не поднимается, причина отображается на странице
  интерфейса. После исправления нажать Restart на интерфейсе.
  Save & Apply сам туннель не перезапускает.
- **Логи** - в System -> System Log или по SSH. Рабочее подключение в режиме
  RAW пишет `RAW config received`, затем `TUN attached, traffic is flowing`.

```sh
logread -e qwdtt0
ip rule show
ip route show table 51820
```

## Лицензия

Этот проект распространяется под лицензией GNU General Public License v3.0.
