# Гибридные XDG-порталы для niri

На второй машине примени конфигурацию через Home Manager и проверь холодный старт, выбор файлов и трансляцию. Сохрани чужие правки. Не меняй системные пакеты, если хватает пользовательских служб. Не делай commit или push без команды.

## Результат проверки на tigerlake, 17 декабря 2026

Активная генерация Home Manager совпала со сборкой коммита `9b45807` для `tigerlake`. Повторное переключение не потребовалось. Проверка прошла в niri 26.04 через клиент D-Bus в текущей пользовательской сессии.

| Сценарий | Результат |
|---|---|
| Холодный старт | Все пять служб перешли из `inactive` в `active` по запросам D-Bus. ScreenCast вернул `u 3`, FileChooser — `u 4`. |
| Открытие | Foot с `app-id=portal-yazi` открылся плавающим. Enter вернул один URI, Ctrl+A и Enter — оба тестовых URI. Код ответа в обоих случаях — `0`. |
| Сохранение | SaveFile вернул выбранный путь с кодом `0`. Клиент записал файл и проверил содержимое чтением. |
| Отмена | При выходе через `q` termfilechooser 1.5.0 вернул `2` и пустой список URI. Приложение может показать ошибку. |
| Трансляция | После запроса Start выбрали красное тестовое окно, затем синее. Проверка цвета в DMA-BUF подтвердила смену изображения. При переходе между окнами и скрытии цели сохранился один `pw_node_id`. После остановки `niri msg -j casts` вернул `[]`. |

Если Start ждёт ответа, выбери окно **после начала запроса**. В тесте выбор до Start оставил цель `Nothing` без узла PipeWire. Вариант тестового клиента с OpenGL падал в `libgstgl`, прямое чтение DMA-BUF прошло успешно.

Проверены команды niri по ID окна. Захват монитора, выбор мышью, вид рамки и поведение в OBS и браузере остаются для ручной проверки.

## Что переносить

Используй одну и ту же версию flake.nix, flake.lock, hm-modules/core/xdg.nix, scripts/scripts_menu.sh и dotfiles/niri на обеих машинах. Если копируешь незакоммиченные правки, проверь их наличие через git diff. Обычный git clone их не переносит.

- Home Manager устанавливает xdg-desktop-portal и бэкенды в профиль пользователя. Модуль публикует файлы D-Bus и юниты systemd в пользовательских каталогах. Drop-in службы сбрасывает XDG_DESKTOP_PORTAL_DIR, в том числе пустое значение от gamescope. Не задавай его явно. Иначе версия 1.22.1 ищет niri-portals.conf только в этом каталоге и пропускает конфигурацию Home Manager.
- В ~/.config/xdg-desktop-portal/niri-portals.conf по умолчанию используются GNOME и GTK. Access и Notification обслуживает GTK, Secret — GNOME Keyring. Для Secret нужен работающий провайдер org.freedesktop.secrets в сессии.
- ScreenCast использует [niri-autoselect-portal](https://codeberg.org/debugloop/niri-autoselect-portal), закреплённый во flake.lock. Он автоматически выбирает Dynamic Cast Target. **Отдельного запроса подтверждения при начале захвата нет.** Любое приложение с доступом к этому порталу может получить текущую цель. Очистка цели скрывает содержимое, но оставляет поток открытым. Stop screencast завершает все сессии PipeWire с динамической целью. Другие захваты остаются активными.
- FileChooser использует [termfilechooser](https://github.com/hunkyburrito/xdg-desktop-portal-termfilechooser) с комплектной обёрткой Yazi и Foot. Правило portal-yazi открывает плавающее окно и скрывает его при трансляции. Программы с собственным диалогом выбора файлов могут обходить портал.

## Установка на чистой машине

Нужны рабочие niri-session, пользовательские systemd и D-Bus, PipeWire и WirePlumber. Выполняй команды из ~/flake-rei в Bash от обычного пользователя. Выбери подходящий профиль. Если профиль новый, сначала добавь его в flake и создай конфигурацию niri для дисплеев этой машины.

```bash
export FLAKE_MACHINE=icelake  # или tigerlake
niri msg version
echo "$XDG_CURRENT_DESKTOP"
systemctl --user is-active graphical-session.target dbus pipewire wireplumber
readlink -f ~/.config/niri/config.kdl
readlink -f ~/.config/niri/generic
niri validate -c "dotfiles/niri/config_$FLAKE_MACHINE.kdl"
```

Если ссылок ещё нет, проверь текущий ~/.config/niri и запусти ./scripts/setup_niri.sh. Скрипт создаёт резервную копию. Войди в сессию niri, если текущий рабочий стол другой. Если службы были намеренно замаскированы пользователем, сначала проверь список. Сними маску только с нужных порталов. Для отсутствующих или просто отключённых служб этот шаг не нужен.

```bash
systemctl --user list-unit-files '*portal*' 'xdg-permission-store*' --state=masked
just qa
just check
just hm
systemctl --user daemon-reload
busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig
```

Для снятия пользовательской маски используй, например, `systemctl --user unmask xdg-desktop-portal.service` до применения Home Manager. Не включай статические службы через enable. Они запускаются по запросу D-Bus. После первой установки можно выйти из сессии и войти заново.

## Проверка с остановленными порталами

Сначала заверши демонстрации и закрой диалоги выбора файлов. Не останавливай xdg-document-portal при работающих Flatpak-приложениях.

```bash
systemctl --user stop xdg-desktop-portal.service
systemctl --user stop niri-autoselect-portal.service xdg-desktop-portal-{termfilechooser,gnome,gtk}.service
busctl --user get-property org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.ScreenCast AvailableSourceTypes
busctl --user get-property org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.FileChooser version
systemctl --user is-active xdg-desktop-portal niri-autoselect-portal xdg-desktop-portal-{termfilechooser,gnome,gtk}
systemctl --user show xdg-desktop-portal -p FragmentPath -p UnsetEnvironment
```

Ожидай `u 3` для ScreenCast, номер версии FileChooser и активные службы. Проверь, что FragmentPath указывает на пользовательский юнит и каталог ~/.nix-profile/share/xdg-desktop-portal/portals содержит niri-autoselect.portal и termfilechooser.portal.

## Проверка в приложениях

1. Открой обычное окно без приватных данных. Начни захват экрана через PipeWire в OBS или браузере. Внутренний запрос разрешения браузера возможен. Диалога GNOME для выбора источника быть не должно.
2. Из нужного окна нажми Mod+O → Niri screencast → Share current window. До выбора цели первый запрос может ждать без превью. После выбора проверь превью. Повтори для другого окна без перезапуска потока. Меню запоминает ID окна до запуска Ghostty. Для выбора другого окна нажми Pick window with mouse и кликни по нему. Esc отменяет выбор. Проверь розово-красную рамку шириной 1 px вокруг выбранного окна. Share current monitor показывает текущий монитор. Hide stream content скрывает картинку. Проверь `niri msg -j casts` во время и после остановки захвата. Должны меняться только цели Window → Output → Nothing при том же pw_node_id. После Stop screencast при единственном потоке ожидай пустой массив.
3. Открой диалог прикрепления файла в приложении с поддержкой портала. Проверь плавающий Foot, выбери файл в Yazi через Enter. Для проверки нескольких файлов положи в каталог два тестовых файла, выдели оба через Ctrl+A и подтверди через Enter. При выходе через q файл не передаётся. В termfilechooser 1.5.0 этот сценарий вернул код 2 вместо кода отмены 1, поэтому приложение может показать ошибку. Для сохранения выбери «Сохранить как» и проверь имя и содержимое результата в тестовом каталоге.
4. Если приложение обходит портал, проверь напрямую через GTK 3 с `GTK_USE_PORTAL=1` только для этого процесса. Не задавай переменную глобально. Для диагностики используй команды ниже.

```bash
cat ~/.config/xdg-desktop-portal/niri-portals.conf
scripts/scripts_menu.sh picklist
journalctl --user -b -u xdg-desktop-portal -u niri-autoselect-portal -u xdg-desktop-portal-termfilechooser -n 80
```

Для возврата диалога GNOME замени значение ScreenCast на gnome в hm-modules/core/xdg.nix. Для стандартного выбора файлов задай FileChooser равным gtk. Примени just hm и перезапусти xdg-desktop-portal.service.
