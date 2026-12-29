#!/usr/bin/env bash

set -e
# ? Çıktı stili: depodaki kopya, tek başına ya da `curl | bash` ile koşulursa GitHub, internet yoksa ev dizinindeki kopya
STIL=$(cat "$(dirname "$(readlink -f "${BASH_SOURCE[0]:-/}")")/../../.dots/.local/lib/KekikStil.sh" 2> /dev/null || curl -fsSL --connect-timeout 5 https://raw.githubusercontent.com/keyiflerolsun/.dotfiles/master/.dots/.local/lib/KekikStil.sh || cat ~/.local/lib/KekikStil.sh) \
    || {
        echo "KekikStil.sh alınamadı, internet bağlantısını denetleyin" >&2; exit 1
    }
eval "$STIL"

CONTAINER_NAME="mongodb"
IMAGE_NAME="mongo:latest"

baslik "mongodb güncelleme" "$IMAGE_NAME"
echo

if ! docker ps -a --format '{{.Names}}' | grep -Eq "^${CONTAINER_NAME}\$"; then
    kotu container "$CONTAINER_NAME bulunamadı"
    exit 1
fi

# Volume'ları hem 'volume' hem 'bind' tipinde olacak şekilde yakalıyoruz
MOUNT_ARGS=$(docker inspect "$CONTAINER_NAME" --format '
  {{range .Mounts}}
    {{- if eq .Type "volume" -}}
      -v {{.Name}}:{{.Destination}}
    {{- else if eq .Type "bind" -}}
      -v {{.Source}}:{{.Destination}}
    {{- end }}
  {{end}}')

if [ -z "$MOUNT_ARGS" ]; then
    uyari volume "hiç volume yok, veri kaybolabilir"
    read -p "    Devam edilsin mi? (E/H) " -n 1 -r < /dev/tty
    echo
    [[ ! $REPLY =~ ^[Ee]$ ]] && exit 1
fi

# * Yeni imaj eski container silinmeden çekilir: indirme düşerse çalışan servis yerinde kalır
bilgi imaj "çekiliyor"
docker pull -q "$IMAGE_NAME" > /dev/null
iyi imaj "$IMAGE_NAME"

docker stop "$CONTAINER_NAME" > /dev/null
docker rm "$CONTAINER_NAME" > /dev/null
iyi eski "durduruldu ve silindi"

docker run -d \
    --name "$CONTAINER_NAME" \
    --restart=unless-stopped \
    -p 27017:27017 \
    -e "MONGO_INITDB_ROOT_USERNAME=🚨🚨🚨USER🚨🚨🚨" \
    -e "MONGO_INITDB_ROOT_PASSWORD=🚨🚨🚨PASS🚨🚨🚨" \
    -e "GLIBC_TUNABLES=glibc.cpu.hwcaps=-SHSTK" \
    $MOUNT_ARGS \
    "$IMAGE_NAME" \
    --auth > /dev/null

iyi yeni "başlatıldı"

bolum "SON LOGLAR"
sleep 2
docker logs --tail 20 "$CONTAINER_NAME"
