### кластер создание
```shell
minikube start -p book-multi --driver=podman --container-runtime=containerd --dns-domain=gulash.home --nodes=3 --cpus=2 --memory=4096mb
```
```shell
helm install traefik traefik/traefik -n traefik --create-namespace
```
```shell
# Панель Traefik: http://localhost:8080/dashboard/
helm upgrade traefik traefik/traefik -n traefik \
  --reuse-values \
  --set ingressRoute.dashboard.enabled=true \
  --set 'ingressRoute.dashboard.entryPoints={web}' \
  --set ports.web.exposedPort=8080 \
  --set ports.websecure.exposedPort=9443
```
### UI Traefik: http://localhost:8080/dashboard/
```shell
open http://localhost:8080/dashboard/
```

```shell
# Gateway API объекты
kubectl apply --server-side -f \
  https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.7.0/standard-install.yaml
```
```shell
# Установка и настройка Istio
istioctl install -y \
  --set profile=minimal \
  --set values.pilot.resources.requests.memory=512Mi
```

### старт кластера
```shell
minikube start -p book-multi
```

### сохранить кластер
```shell
minikube stop -p book-multi
```

### какие кластеры доступны
```shell
kubectl config get-clusters  
```

###Сделать namespace по умолчанию
#### Она редактирует файл ~/.kube/config, а именно поле namespace в текущем контексте
```shell
kubectl config set-context --current --namespace=kiada
```

### запуск тунеля
```shell
minikube tunnel -p book-multi
```

### ControlPlane taints - node только control plane сущности
```shell
# node только control plane сущности
kubectl taint nodes book-multi node-role.kubernetes.io/control-plane:NoSchedule 
```
### Node Labes
```shell
clear
kubectl label node book-multi-m02 kiada.app/node-role=front-end
kubectl label node book-multi-m03 kiada.app/node-role=back-end
```

### Monitoring 
```shell
helm install kps prometheus-community/kube-prometheus-stack -n monitoring --create-namespace
```
```shell
kubectl get pods -n monitoring -w
```

### Deploy over apply + rollout
```shell
./_deploy.sh --namespace "kiada" --app "kiada-ssl" --manifest "./all.kiada.yaml"
```
```shell
./_deploy.sh --namespace "kiada" --app "quote" --manifest "./all.quote.yml"
```
```shell
./_deploy.sh --namespace "kiada" --app "quiz-api" --manifest "./all.quiz.yml"
```

### UI внутри Podman 
```shell
# логин и пароль gulash
podman run -d --name desktop \
  --shm-size=1gb \
  -p 127.0.0.1:3001:3001 \
  -e CUSTOM_USER=gulash -e PASSWORD=gulash \
  -v desktop-config:/config \
  lscr.io/linuxserver/webtop:ubuntu-xfce
```

```shell
open https://localhost:3001
```