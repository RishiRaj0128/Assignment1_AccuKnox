# Wisecow on Kubernetes

This repo containerizes [nyrahul/wisecow](https://github.com/nyrahul/wisecow) and deploys it to Kubernetes behind an NGINX Ingress with TLS termination and a GitHub Actions CI/CD workflow. It adds `Dockerfile`, `k8s/` manifests, `kind-config.yaml`, and `.github/workflows/ci-cd.yml`.

## Local Test Environment

I tested this on Windows 11 with Docker Desktop and `minikube` (`docker` driver). A `kind-config.yaml` file is also included for the `kind` local alternative (ports 80/443 mapped), while the CI workflow creates a temporary `kind` cluster to verify the manifests.

## Build and Run Locally (Docker)

```powershell
docker build -t rishiraj01/wisecow:latest .
docker run -d -p 4499:4499 --name wisecow rishiraj01/wisecow:latest
curl.exe http://localhost:4499
```

## Dockerfile Notes

Things I ran into while building and testing the image:
- `fortune-mod` with `--no-install-recommends` on Debian installs no fortune database, which prints `No fortunes found` and makes `cowsay` hang waiting on stdin. Adding `fortunes-min` fixes this.
- `/usr/games` is not in the default `PATH` on Debian images, so `ENV PATH="/usr/games:${PATH}"` is required for `fortune` and `cowsay`.
- `wisecow.sh` calls `nc -lN 4499`, so `netcat-openbsd` is required (`netcat-traditional` rejects `-N`).
- The container runs as `USER nobody`; `/app` is chowned to `nobody:nogroup` so `wisecow.sh` can create its `response` FIFO.

## Deploy on Minikube

1. Start `minikube`, enable ingress, and wait for the controller:

```powershell
minikube start --driver=docker
minikube addons enable ingress
kubectl wait --namespace ingress-nginx --for=condition=ready pod --selector=app.kubernetes.io/component=controller --timeout=120s
```

2. Create the TLS secret (see the TLS section below), then apply the manifests:

```powershell
kubectl apply -f k8s/
kubectl get pods,svc,ingress
```

3. Map `127.0.0.1 wisecow.local` in `C:\Windows\System32\drivers\etc\hosts` (Notepad as Administrator), start the tunnel in a separate Administrator PowerShell window, and test:

```powershell
minikube tunnel
curl.exe -vk https://wisecow.local
```

## TLS

TLS terminates at the NGINX Ingress (`k8s/ingress.yaml`) using a self-signed certificate stored in the `wisecow-tls` secret. On Windows Git Bash, prefix `openssl` with `MSYS_NO_PATHCONV=1` so Git Bash does not rewrite `-subj` into a `C:/Program Files/Git/...` path:

```bash
MSYS_NO_PATHCONV=1 openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout tls.key -out tls.crt \
  -subj "/CN=wisecow.local/O=wisecow" \
  -addext "subjectAltName=DNS:wisecow.local"
kubectl create secret tls wisecow-tls --key tls.key --cert tls.crt
```

Verify the served certificate subject and issuer:

```bash
echo | openssl s_client -connect wisecow.local:443 -servername wisecow.local 2>/dev/null | openssl x509 -noout -subject -issuer
```

## CI/CD

`.github/workflows/ci-cd.yml` triggers on push to `main`:
- `build`: builds `Dockerfile` and pushes `rishiraj01/wisecow` tagged with `${{ github.sha }}` and `latest`.
- `deploy`: verifies the manifests on a temporary `kind` cluster created inside the GitHub Actions runner (`kubectl apply -f k8s/`, `kubectl set image`, `kubectl rollout status`). The temporary cluster is thrown away after the job finishes. To target a local cluster with a self-hosted runner instead, change `runs-on: ubuntu-latest` to `runs-on: self-hosted` and remove the `Install kind and create cluster` step.

The first workflow run failed on Docker Hub login because the secrets were empty; after adding both repository secrets, the re-run passed.

| GitHub Secret | Value |
| --- | --- |
| `DOCKERHUB_USERNAME` | `rishiraj01` |
| `DOCKERHUB_TOKEN` | Docker Hub access token (`Read & Write`) |

## Troubleshooting

| Error / Symptom | Cause | Fix |
| --- | --- | --- |
| `exec ./wisecow.sh: no such file or directory` | Windows CRLF line endings in `wisecow.sh` | Convert to LF (`sed -i 's/\r$//' wisecow.sh`) and rebuild |
| `No fortunes found` and `curl` hangs | `fortunes-min` missing from image | Install `fortunes-min` alongside `fortune-mod` |
| `nc: invalid option -- 'N'` | Wrong netcat variant installed | Install `netcat-openbsd` |
| `ImagePullBackOff` | Docker Hub repo private or wrong image name | Confirm `rishiraj01/wisecow` is public |
| Ingress webhook error on `kubectl apply` | Ingress controller still starting | Re-run `kubectl wait` on `ingress-nginx` controller pod |
| Connection refused on port 443 | `minikube tunnel` not running or hosts entry missing | Run `minikube tunnel` as Admin and check `hosts` file |
| `openssl` `-subj` path error in Git Bash | MSYS path conversion rewrites `/CN=...` | Prefix the command with `MSYS_NO_PATHCONV=1` |
| `Username and password required` in Actions | `DOCKERHUB_USERNAME` or `DOCKERHUB_TOKEN` missing or in wrong scope | Add both as repository secrets and re-run |

## Verification

Confirmed locally on Windows 11 with Docker Desktop and `minikube`:
- Image built and pushed to `rishiraj01/wisecow`
- 2 `wisecow` pods `Running`
- `wisecow-tls` secret created
- `curl.exe -vk https://wisecow.local` returned `HTTP 200` with the cowsay output through the ingress
- Certificate served by the ingress is the self-signed `CN=wisecow.local` cert from the `wisecow-tls` secret, checked with `openssl s_client`

## Screenshots

- [x] `docs/screenshots/pods.png` — `kubectl get pods` and `kubectl get svc`
- [x] `docs/screenshots/secret.png` — `kubectl get ingress` and `kubectl get secret wisecow-tls`
- [x] `docs/screenshots/rollout.png` — local `minikube` `kubectl rollout status` and `rollout history`
- [x] `docs/screenshots/curl-https.png` — `curl.exe -vk https://wisecow.local`
- [x] `docs/screenshots/browser.png` — Wisecow page in browser over HTTPS
- [x] `docs/screenshots/cert-subject.png` — `openssl s_client` certificate subject/issuer check
- [x] `docs/screenshots/github-actions.png` — green GitHub Actions run

![Pods and Service](docs/screenshots/pods.png)
![Ingress and TLS Secret](docs/screenshots/secret.png)
![Deployment Rollout](docs/screenshots/rollout.png)
![Curl over HTTPS](docs/screenshots/curl-https.png)
![Browser over HTTPS](docs/screenshots/browser.png)
![Certificate subject check](docs/screenshots/cert-subject.png)
![GitHub Actions CI/CD](docs/screenshots/github-actions.png)

## Pending

- [x] Initialize git and verify `tls.key` and `tls.crt` stay ignored
- [x] Push to public GitHub repo (`https://github.com/RishiRaj0128/Assignment1_AccuKnox`)
- [x] Add `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` in GitHub Actions secrets
- [x] Confirm a green GitHub Actions CI/CD run on `main`
- [x] Capture and commit `docs/screenshots/github-actions.png`
