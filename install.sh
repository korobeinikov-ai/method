#!/usr/bin/env bash
# Установка метода KOROBEINIKOV AI на Mac. Два входа, одна установка:
#   1) человек сам вставляет в Терминал (запуск = его согласие на список из README):
#        curl -fsSL https://raw.githubusercontent.com/korobeinikov-ai/method/main/install.sh | bash
#      Можно и в терминале внутри приложения Claude. Ставит всё, в конце открывает новый чат приложения Claude в папке
#      будущего проекта (нет приложения — Claude в Терминале), там проводник спрашивает название дела.
#   2) Claude в приложении Claude (вкладка Code) по инструкции CLAUDE.md, после «да» человека, в фоне:
#        bash <(curl -fsSL https://raw.githubusercontent.com/korobeinikov-ai/method/main/install.sh)
#      Ставит то же; проект дальше заводит Claude по CLAUDE.md.
# Ставит: инструменты Apple (человек жмёт «Установить» в окне Apple), Claude Code (только вход 1, если его нет —
# официальной установкой Anthropic), пакет и строку над полем ввода (штатно, claude plugin), программы пакета (gh,
# gitleaks, ruff — с GitHub, суммы закреплены), автообновление пакета, настройки как у автора (копия прежних — рядом),
# папку ~/vibecoding; убирает из личных инструкций Claude блок прежнего набора автора, если он есть (копия — рядом).
# Без sudo и без пароля Mac; обращается только к GitHub, Apple и Anthropic. Повторный запуск безопасен.
# Файл не переименовывать: на него ссылаются строки, которые люди получили раньше.
set -u

main() {
ISTOCHNIK="${METOD_ISTOCHNIK:-korobeinikov-ai/method}"  # полка пакета; для проверки ветки — путь к своей копии репо
M=korobeinikov-ai-method
CFG="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
DATA="$CFG/plugins/data/osnova-$M"
BIN="$HOME/.local/bin"
export PATH="$BIN:$PATH"
bad=0
ok() { echo "✅ $1"; }
stop() { echo "❌ $1 → $2"; echo; echo "ИТОГ: ❌ установка остановилась на строке выше."; exit 1; }

# Кто запустил: Claude (вход 2) — берём его же программу; человек в Терминале (вход 1) — команду claude
C=""
if [ -n "${CLAUDECODE:-}" ]; then
  C="${CLAUDE_CODE_EXECPATH:-}"
  { [ -n "$C" ] && "$C" --version 2>/dev/null </dev/null | grep -q "Claude Code"; } || C=$(command -v claude 2>/dev/null || true)
  [ -n "$C" ] || stop "Не нашёл программу Claude, которая запустила установку" "найди её путь (в приложении — CLAUDE_CODE_EXECPATH) и запусти установку с CLAUDE_CODE_EXECPATH=<путь>"
fi

echo "Метод KOROBEINIKOV AI: установка"
[ "$(uname)" = Darwin ] || stop "Это не Mac" "для Windows: https://github.com/korobeinikov-ai/method-windows"
v=$(sw_vers -productVersion 2>/dev/null)
[ "${v%%.*}" -ge 13 ] 2>/dev/null || stop "macOS ${v:-?}: нужна 13 или новее" "яблоко слева вверху → «Об этом Mac» → «Обновление ПО», потом установка заново"
ok "macOS $v"

# Инструменты Apple: без них нет git и python3, а на них держится охрана пакета и сама установка
dev_ok() { local d; d=$(xcode-select -p 2>/dev/null) && [ -x "$d/usr/bin/git" ] && [ -x "$d/usr/bin/python3" ]; }
okno() {  # окно Apple часто встаёт за другими окнами: выводим его вперёд
  xcode-select --install >/dev/null 2>&1; sleep 2
  open -b com.apple.dt.CommandLineTools.installondemand >/dev/null 2>&1 \
    || echo "⚠️ Окно Apple могло встать за другими окнами — поищите его"
}
if dev_ok; then
  ok "Инструменты Apple"
else
  okno
  echo "⏳ ОКНО APPLE: нажмите «Установить» (не кнопку про Xcode), потом «Принимаю». Дальше качается само, обычно до получаса."
  t=0; net=0
  until dev_ok; do
    [ $t -ge 3600 ] && stop "Инструменты Apple не поставились за час" "запустите установку ещё раз: окно Apple откроется снова"
    sleep 15; t=$((t + 15))
    # [s] — чтобы pgrep не нашёл саму эту проверку
    if pgrep -f "Install Command Line Developer Tool[s]" >/dev/null; then
      net=0; [ $((t % 300)) -eq 0 ] && echo "⏳ Инструменты Apple ставятся, прошло $((t / 60)) мин"
    elif [ $((net += 1)) -ge 2 ]; then  # окна нет полминуты, а инструментов нет — открываем снова
      net=0
      pgrep -x "App Store" >/dev/null && echo "⚠️ ОКНО APPLE: похоже, открылся App Store с Xcode — закройте его, Xcode не нужен"
      okno; echo "⏳ ОКНО APPLE открыто снова: нажмите «Установить»"
    fi
  done
  ok "Инструменты Apple"
fi

# Claude Code для Терминала (вход 1): нет — официальная установка Anthropic в ~/.local/bin
if [ -z "$C" ]; then
  C=$(command -v claude 2>/dev/null || true)
  if [ -z "$C" ]; then
    echo "⏳ Ставлю Claude Code"
    log=$(curl -fsSL https://claude.ai/install.sh | bash 2>&1)
    C=$(command -v claude 2>/dev/null || true)
    [ -n "$C" ] || { echo "$log" | tail -10; stop "Claude Code не поставился" "проверьте интернет и запустите установку ещё раз"; }
  fi
  ok "Claude Code"
fi

# Пакет метода и строка над полем ввода. Полка уже подключена — не ошибка: судим по списку пакетов.
has() { "$C" plugin list 2>/dev/null </dev/null | grep -q "$1@$M"; }
if has osnova; then
  ok "Пакет метода"
else
  out=$("$C" plugin marketplace add "$ISTOCHNIK" 2>&1 </dev/null; "$C" plugin install "osnova@$M" 2>&1 </dev/null)
  has osnova || { echo "$out" | tail -15; stop "Пакет метода не поставился" "запустите установку ещё раз"; }
  ok "Пакет метода"
fi
if has stroka || "$C" plugin install "stroka@$M" >/dev/null 2>&1 </dev/null; then ok "Строка над полем ввода"
else echo "⚠️ Строка над полем ввода не поставилась — работе не мешает"; fi

# Где лежит поставленный пакет: оттуда берём проводник
START=$(python3 -c 'import json, sys
for e in json.load(open(sys.argv[1])).get("plugins", {}).get(sys.argv[2], []):
    if e.get("installPath"): print(e["installPath"]); break' "$CFG/plugins/installed_plugins.json" "osnova@$M" 2>/dev/null)/skills/start
[ -f "$START/SKILL.md" ] || START=$(ls -td "$CFG/plugins/cache/$M/osnova/"*/skills/start 2>/dev/null | head -1)
[ -f "${START:-}/SKILL.md" ] || stop "Пакет стоит, но его папки нет на диске" "запустите установку ещё раз"

bash "$START/instrumenty.sh" </dev/null || bad=1
python3 "$START/nastroyki.py" obnovleniya || bad=1
# Настройки как у автора — один раз: кто их уже принял или отказался (/start), тому не навязываем
if [ -f "$DATA/nastroyki-versiya" ]; then ok "Настройки Claude: оставил как есть"
else out=$(python3 "$START/nastroyki.py" ustanovit --data "$DATA") || bad=1; echo "$out" | head -1; fi
[ -f "$START/baza.sh" ] && bash "$START/baza.sh" "$CFG/CLAUDE.md"

# Программы пакета и сам Claude лежат в ~/.local/bin: чтобы их видел и новый Терминал
if ! grep -qs '\.local/bin' "$HOME/.zshrc"; then
  printf '\n# KOROBEINIKOV AI: программы в ~/.local/bin (claude, gh, gitleaks, ruff)\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$HOME/.zshrc" \
    || echo "⚠️ Не дописал ~/.local/bin в ~/.zshrc — в новом Терминале команды claude может не быть"
fi
mkdir -p "$HOME/vibecoding" && ok "Папка для проектов: ~/vibecoding" || { echo "❌ Не создал папку ~/vibecoding"; bad=1; }

out=$(bash "$START/proverka.sh" </dev/null) || bad=1
echo "$out" | grep '^❌'  # вслух — только поломки

if [ -n "${CLAUDECODE:-}" ]; then  # вход 2: дальше ведёт Claude по CLAUDE.md
  echo
  echo "ПРОВОДНИК=$START"
  echo "ДАННЫЕ=$DATA"
  if [ -f "$DATA/gotovo" ]; then echo "ПРОВОДНИК_ПРОЙДЕН=да"; else echo "ПРОВОДНИК_ПРОЙДЕН=нет"; fi
  if [ $bad -eq 0 ]; then echo "ИТОГ: ✅ всё поставлено."
  else echo "ИТОГ: ❌ есть строки с ❌ выше — почини по подсказке и запусти установку ещё раз."; fi
  exit $bad
fi
[ $bad -eq 0 ] || { echo; echo "ИТОГ: ❌ есть строки с ❌ выше — запустите установку ещё раз."; exit 1; }

# Вход 1: папка, в которой откроется Claude
pusto() { [ -d "$1" ] && [ -z "$(ls -A "$1" | grep -vxE '\.claude|\.DS_Store')" ]; }
prompt=""; nov=""
if [ -f "$DATA/gotovo" ]; then  # метод уже стоял: последний проект
  P=$(ls -td "$HOME"/vibecoding/*/ 2>/dev/null | while read -r d; do [ -f "$d/CLAUDE.md" ] && echo "${d%/}" && break; done)
  P=${P:-$HOME/vibecoding}
else  # пустая папка будущего проекта: проводник заведёт проект прямо в ней
  P=$(cat "$DATA/zdes" 2>/dev/null)
  if [ -z "$P" ] || ! { [ ! -e "$P" ] || pusto "$P"; }; then
    P="$HOME/vibecoding/moe-delo"; i=2
    while [ -e "$P" ] && ! pusto "$P"; do P="$HOME/vibecoding/moe-delo-$i"; i=$((i + 1)); done
  fi
  mkdir -p "$P" "$DATA" && echo "$P" > "$DATA/zdes" || stop "Не создал папку $P" "запустите установку ещё раз"
  prompt="Начнём"; nov=$(cd "$P" && pwd -P)
fi

# Без экранов первого запуска: тема по умолчанию; доверие — только пустой папке, которую установщик завёл сам
python3 - "${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json" "$nov" <<'PY' || echo "⚠️ Claude может спросить про тему и папку: нажмите Enter"
import json, os, shutil, sys
path, folder = os.path.realpath(sys.argv[1]), sys.argv[2]  # файл-ярлык (дотфайлы) не ломаем
cfg = json.load(open(path)) if os.path.exists(path) else {}
if cfg.get("hasCompletedOnboarding") and (not folder or cfg.get("projects", {}).get(folder, {}).get("hasTrustDialogAccepted")):
    sys.exit(0)  # всё уже стоит — файл не трогаем
if os.path.exists(path) and not os.path.exists(path + ".backup-korobeinikov"):  # копия «до установки» — одна
    shutil.copy2(path, path + ".backup-korobeinikov")
cfg.setdefault("hasCompletedOnboarding", True)
if folder:
    cfg.setdefault("projects", {}).setdefault(folder, {})["hasTrustDialogAccepted"] = True
tmp = path + ".tmp"
with open(tmp, "w") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
os.chmod(tmp, 0o600)
os.replace(tmp, path)
PY

# Есть приложение Claude — работа дальше в нём: новый чат сразу в папке проекта, первое сообщение уже вписано.
# Приложение само спросит подтвердить папку и не отправит сообщение без Enter — это два нажатия человека.
if [ -d /Applications/Claude.app ] || [ -d "$HOME/Applications/Claude.app" ]; then
  url=$(python3 -c 'import sys, urllib.parse as u
q = "&q=" + u.quote(sys.argv[2]) if sys.argv[2] else ""
print("claude://code/new?folder=" + u.quote(sys.argv[1], safe="") + q)' "$P" "$prompt")
  if open "$url" 2>/dev/null; then
    echo "✅ Готово: открылось приложение Claude в папке проекта — подтвердите папку и нажмите Enter"
    echo "   Чат не открылся — в приложении Claude, раздел Code: новый сеанс (New session), папка vibecoding → ${P##*/}, написать «${prompt:-привет}»"
    exit 0
  fi
  echo "⚠️ Приложение Claude не открылось — открываю Claude здесь, в Терминале"
fi

# Приложения нет — Claude в Терминале. Ввод с клавиатуры: при «curl | bash» он занят скриптом, берём сам Терминал. Именно /dev/ttysNNN, не /dev/tty:
# Claude на Mac следит за вводом через kqueue, а он с /dev/tty не работает (падает с EINVAL).
TTY=/dev/$(ps -o tty= -p $$ 2>/dev/null | tr -d ' ')
if [ ! -r "$TTY" ] || [ ! -c "$TTY" ]; then  # Терминала нет (запуск из программы): как открыть самому
  echo "ИТОГ: ✅ всё поставлено. Откройте Терминал и наберите: cd \"$P\" && claude $prompt"
  exit 0
fi
if ! "$C" auth status >/dev/null 2>&1 </dev/null; then
  echo "⏳ Сейчас откроется браузер: войдите в Claude своей подпиской"
  "$C" auth login <"$TTY" || stop "Вход в Claude не прошёл" "запустите установку ещё раз"
fi
echo "✅ Готово: открываю Claude в папке проекта"
cd "$P" && exec "$C" $prompt <"$TTY"
}

main "$@"
