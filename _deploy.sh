#!/usr/bin/env bash
# Выкат Deployment с ожиданием результата и автоматическим откатом.
set -euo pipefail

usage() {
  cat <<'EOF'
Использование:
  chmod +x _deploy.sh

  ./_deploy.sh --namespace NS --app APP --manifest FILE [--timeout 15m]
  --namespace  namespace, где живёт Deployment (обязательный)
  --app        имя Deployment и значение метки app (обязательный)
  --manifest   путь к YAML-файлу (обязательный)
  --timeout    общий лимит ожидания; по умолчанию 0 = без лимита,
               зависание ловит progressDeadlineSeconds
  -h, --help   эта справка

Значение можно писать через пробел или через "=": --app kiada-ssl, --app=kiada-ssl
EOF
}

die() {
  echo "Ошибка: $1" >&2
  echo "Справка: ./deploy.sh --help" >&2
  exit 2   # 2 = неверный вызов, 1 = не удался релиз
}

NS=""
APP=""
MANIFEST=""
TIMEOUT="0"

while [[ $# -gt 0 ]]; do
  # Шаг 1: отделяем имя от значения
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --*=*)     name="${1%%=*}"; value="${1#*=}"; shift ;;
    --*)       [[ $# -ge 2 && "$2" != --* ]] || die "у $1 нет значения"
               name="$1"; value="$2"; shift 2 ;;
    *)         die "непонятный аргумент: $1" ;;
  esac

  # Шаг 2: раскладываем по переменным
  case "$name" in
    --namespace) NS="$value" ;;
    --app)       APP="$value" ;;
    --manifest)  MANIFEST="$value" ;;
    --timeout)   TIMEOUT="$value" ;;
    *)           die "неизвестный параметр: $name" ;;
  esac
done

[[ -n "$NS" ]]       || die "не задан --namespace"
[[ -n "$APP" ]]      || die "не задан --app"
[[ -n "$MANIFEST" ]] || die "не задан --manifest"
[[ -n "$TIMEOUT" ]]  || die "пустой --timeout"
[[ -f "$MANIFEST" ]] || die "файл не найден: $MANIFEST"

DEPLOY="deployment/${APP}"

# Номер текущей ревизии; пусто, если Deployment ещё не существует
revision() {
  kubectl get "$DEPLOY" -n "$NS" --ignore-not-found \
    -o jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}'
}

# Диагностика не должна прервать откат, поэтому || true
diagnostics() {
  kubectl describe "$DEPLOY" -n "$NS" || true
  kubectl get rs,pods -n "$NS" -l "app=${APP}" -o wide || true
  kubectl describe pods -n "$NS" -l "app=${APP}" || true
  kubectl logs -n "$NS" -l "app=${APP}" --all-containers --prefix --tail=50 || true
}

# 1. Запоминаем, куда откатываться
OLD_REV="$(revision)"

# 2. Выкатываем. Без -n: namespace указан у каждого объекта в манифесте
kubectl apply -f "$MANIFEST"

# 3. Ждём результат
if kubectl rollout status "$DEPLOY" -n "$NS" --timeout="$TIMEOUT"; then
  echo "Релиз успешен: ${DEPLOY}"
  exit 0
fi

# 4. Неудача: сначала диагностика, потом откат (после отката плохие поды исчезнут)
echo "Релиз не удался, собираю диагностику" >&2
diagnostics >&2

NEW_REV="$(revision)"
if [[ -z "$OLD_REV" ]]; then
  echo "Это первый релиз, откатываться некуда" >&2
elif [[ "$OLD_REV" == "$NEW_REV" ]]; then
  echo "Шаблон пода не менялся, undo не поможет: проверьте ConfigMap и Secret" >&2
else
  echo "Откатываю на ревизию ${OLD_REV}" >&2
  kubectl rollout undo "$DEPLOY" -n "$NS" --to-revision="$OLD_REV"
  # Откат тоже выкат, его результат тоже нужно дождаться
  kubectl rollout status "$DEPLOY" -n "$NS" --timeout="$TIMEOUT"
  echo "Откат выполнен" >&2
fi

exit 1   # релиз не удался