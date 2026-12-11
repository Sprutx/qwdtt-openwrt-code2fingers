#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Установщик qWDTT для OpenWrt одной командой - форк Sprutx/qwdtt-openwrt-code2fingers.
#
#   sh <(wget -O - https://raw.githubusercontent.com/Sprutx/qwdtt-openwrt-code2fingers/main/install.sh)
#
# Добавляет подписанный feed форка и его ключ, затем ставит клиент и страницу
# LuCI. Обслуживает оба менеджера пакетов: 25.12 и новее читают индекс apk,
# 24.10 - индекс opkg; оба лежат на одном сайте, по разным путям.
#
# Поверх установки основного проекта (code2fingers) скрипт переключает роутер
# на feed форка: файлы feed у них общие, ключи - разные.
#
# Ничего не настраивает и не запускает: адрес сервера, пароль и прочее -
# секреты, их задают потом, в LuCI или через UCI.

set -eu

REPO_OWNER=Sprutx
REPO_NAME=qwdtt-openwrt-code2fingers
FEED_BASE="https://sprutx.github.io/${REPO_NAME}"
# 25.12 и 24.10 в адресах feed ниже - ветки OpenWrt, под которые собирает
# .github/openwrt-targets.json; новую ветку добавлять в обоих местах.

# Свой файл, а не строка в customfeeds: повторный запуск перезаписывает его,
# а не дублирует, и убрать feed - один rm. Файлы feed - те же, что у основного
# проекта: так у роутера один feed qwdtt, а не два с одинаковыми пакетами.
# Ключ apk - под своим именем: ключ основного проекта остаётся на месте.
APK_KEY_DEST=/etc/apk/keys/qwdtt-sprutx.pem
APK_FEED_LIST=/etc/apk/repositories.d/qwdtt.list
OPKG_FEED_CONF=/etc/opkg/qwdtt.conf

CORE_PKGS="qwdtt-client luci-proto-qwdtt"
I18N_PKG="luci-i18n-qwdtt-ru"

WANT_I18N=1

msg()  { printf '\033[1;32m[qwdtt]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[qwdtt]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[qwdtt]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
	cat <<EOF
Использование: install.sh [-en] [-b URL] [-h]

  -en       не ставить русский перевод LuCI ($I18N_PKG)
  -b URL    другой адрес feed (для проверки на тестовом feed)
  -h        эта справка

Запуск на роутере от root:
  sh <(wget -O - https://raw.githubusercontent.com/$REPO_OWNER/$REPO_NAME/main/install.sh)

Ключи - после команды:
  sh <(wget -O - .../install.sh) -en
EOF
	exit 0
}

while [ $# -gt 0 ]; do
	case "$1" in
	# -e - прежнее написание, оно ещё есть в старых инструкциях.
	-en|-e) WANT_I18N=0 ;;
	-b) [ $# -ge 2 ] || die "-b: нужен URL"; FEED_BASE=$2; shift ;;
	-h) usage ;;
	*) warn "неизвестный ключ $1"; usage ;;
	esac
	shift
done

[ "$(id -u)" = 0 ] || die "запустите от root."

fetch() { # fetch URL DEST
	if command -v wget >/dev/null 2>&1; then
		wget -qO "$2" "$1"
	elif command -v curl >/dev/null 2>&1; then
		curl -fsSL -o "$2" "$1"
	else
		die "нет ни wget, ни curl."
	fi
}

# Архитектура пакетов роутера, например aarch64_cortex-a53. Не из
# `apk --print-arch`: он печатает семейство CPU, например mipsel для mipsel_24kc.
detect_pkgarch() {
	arch=$(sed -n "s/^DISTRIB_ARCH='\(.*\)'/\1/p" /etc/openwrt_release 2>/dev/null || true)
	if [ -z "$arch" ] && command -v opkg >/dev/null 2>&1; then
		arch=$(opkg print-architecture 2>/dev/null |
			awk 'BEGIN{m=0}{if($3>m){m=$3;a=$2}}END{print a}' || true)
	fi
	[ -n "$arch" ] || arch=$(uname -m)
	printf '%s\n' "$arch"
}

install_via_feed() {
	arch=$(detect_pkgarch)
	[ -n "$arch" ] || die "не удалось определить архитектуру пакетов."

	key_url="$FEED_BASE/qwdtt.pem"
	feed_url="$FEED_BASE/releases/25.12/$arch/packages.adb"

	msg "архитектура:  $arch"

	# Ключ нужен до `apk update`: тогда подписанный индекс feed проходит
	# проверку, и пакеты ставятся доверенными (без --allow-untrusted).
	msg "ключ:         $key_url"
	mkdir -p /etc/apk/keys /etc/apk/repositories.d
	keyfile=$(mktemp) || die "не удалось создать временный файл для ключа"
	fetch "$key_url" "$keyfile" ||
		die "не удалось скачать ключ: $key_url"
	grep -q "BEGIN PUBLIC KEY" "$keyfile" 2>/dev/null ||
		die "скачанный ключ - не открытый ключ PEM. Feed опубликован?"
	mv "$keyfile" "$APK_KEY_DEST"
	chmod 644 "$APK_KEY_DEST"

	msg "feed:         $feed_url"
	fetch "$feed_url" /dev/null ||
		die "нет пакетов qwdtt для $arch: нет файла $feed_url"
	printf '%s\n' "$feed_url" >"$APK_FEED_LIST"

	msg "apk update"
	# Он падает, если не читается любой feed; наш проверен выше.
	apk update || warn "apk update прочитал не все feed; продолжаю"

	# --upgrade: `apk add` не трогает уже установленный пакет. Без него
	# повторный запуск ради новой версии молча оставит старую. Он же снимает
	# закрепление пакета, поставленного файлом: дальше пакет идёт из feed.
	msg "установка:    $CORE_PKGS"
	# shellcheck disable=SC2086
	apk add --upgrade $CORE_PKGS

	if [ "$WANT_I18N" = 1 ]; then
		apk add --upgrade "$I18N_PKG" ||
			warn "не удалось поставить $I18N_PKG (это только перевод; пропускаю)"
	fi

	msg "готово."
	post_install_hint
}

install_via_opkg() {
	arch=$(detect_pkgarch)
	[ -n "$arch" ] || die "не удалось определить архитектуру пакетов."

	key_url="$FEED_BASE/qwdtt-usign.pub"
	feed_url="$FEED_BASE/releases/24.10/$arch"

	msg "архитектура:  $arch"

	command -v usign >/dev/null 2>&1 ||
		die "нет usign: opkg нечем проверить подписанный feed. Сначала поставьте usign."

	msg "ключ:         $key_url"
	mkdir -p /etc/opkg/keys
	# mktemp, а не постоянное имя в /tmp: установщик работает от root, и
	# заранее созданный по известному пути файл позволил бы подменить ключ.
	keyfile=$(mktemp) || die "не удалось создать временный файл для ключа"
	fetch "$key_url" "$keyfile" ||
		die "не удалось скачать ключ: $key_url"

	# Имя файла в /etc/opkg/keys - id самого ключа: opkg берёт id подписавшего
	# из подписи и ищет файл с таким именем.
	keyid=$(usign -F -p "$keyfile" 2>/dev/null) ||
		die "скачанный ключ - не открытый ключ usign. Feed опубликован?"
	echo "$keyid" | grep -qx '[0-9a-f]\{16\}' ||
		die "скачанный ключ - не открытый ключ usign. Feed опубликован?"
	mv "$keyfile" "/etc/opkg/keys/$keyid"
	msg "id ключа:     $keyid"

	msg "feed:         $feed_url"
	fetch "$feed_url/Packages.gz" /dev/null ||
		die "нет пакетов qwdtt для $arch: нет файла $feed_url/Packages.gz"
	printf 'src/gz qwdtt %s\n' "$feed_url" >"$OPKG_FEED_CONF"

	msg "opkg update"
	# Он падает, если не читается любой feed; наш проверен выше.
	opkg update || warn "opkg update прочитал не все feed; продолжаю"

	msg "установка:    $CORE_PKGS"
	# shellcheck disable=SC2086
	opkg install $CORE_PKGS
	# `opkg install` не трогает уже установленный пакет: без этого повторный
	# запуск ради новой версии оставит старую. Идёт вторым: `opkg upgrade`
	# работает только с установленными пакетами.
	# shellcheck disable=SC2086
	opkg upgrade $CORE_PKGS ||
		warn "opkg upgrade сообщил об ошибке; см. вывод выше"

	if [ "$WANT_I18N" = 1 ]; then
		opkg install "$I18N_PKG" ||
			warn "не удалось поставить $I18N_PKG (это только перевод; пропускаю)"
		opkg upgrade "$I18N_PKG" ||
			warn "не удалось обновить $I18N_PKG (это только перевод; пропускаю)"
	fi

	msg "готово."
	post_install_hint
}

post_install_hint() {
	cat <<'EOF'

Дальше
  1. Создайте туннель. В LuCI: Сеть -> Интерфейсы -> Добавить новый интерфейс,
     имя qwdtt0, протокол qWDTT. На вкладке qWDTT вставьте ссылку qwdtt://...
     и нажмите «Импорт из ссылки». Через UCI:

       uci set network.qwdtt0=interface
       uci set network.qwdtt0.proto='qwdtt'
       uci set network.qwdtt0.ip4table='51820'
       uci set network.qwdtt0.peer_host='АДРЕС_СЕРВЕРА'
       uci set network.qwdtt0.password='ПАРОЛЬ'
       uci set network.qwdtt0.device_id='router1'

  2. Направьте в него LAN:

       uci set network.qwdtt0_rule=rule
       uci set network.qwdtt0_rule.in='lan'
       uci set network.qwdtt0_rule.lookup='51820'
       uci set network.qwdtt0_rule.priority='9999'
       uci commit network
       ifup qwdtt0

  Обход туннеля - /etc/qwdtt-bypass.txt. Туннель только при ограничениях -
  qwdtt-failover. Подробно - README форка:
  https://github.com/Sprutx/qwdtt-openwrt-code2fingers

  Пароль - секрет: не публикуйте его и не пересылайте.
EOF
}

if command -v apk >/dev/null 2>&1; then
	install_via_feed
elif command -v opkg >/dev/null 2>&1; then
	install_via_opkg
else
	die "не найден менеджер пакетов (apk или opkg)."
fi
