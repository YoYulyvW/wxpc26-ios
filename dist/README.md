# wxpc26 一键配置（App 接入）

**前提**：wxpc26 已经装好、8088 能开工作台（`/opt/wxpc26/wxpc26-linux-amd64/wxpc26`）。
本脚本不碰二进制、不碰 data，把 App 需要的东西一次补齐：

| 装什么 | 作用 |
|---|---|
| nginx 门（8090） | Token 校验，只放行 `/healthz` 和 `/api/` |
| 更新器（9099） | 网关页的系统指标（CPU/内存/磁盘）+ 本体升级/回滚 |
| 两个 Token | API Token（App 用）、更新器 Token（更新器页用） |
| 开机自启 | wxpc26 + wxpc26-updater + nginx 三个服务 |

## 用法

```bash
sudo ./wxpc26-setup.sh
```

装完直接打印：

```
服务器地址     http://<IP>:8090
API Token      <32 位>
更新器地址     http://<IP>:8090/updater
更新器 Token   <40 位>
```

Token 存在 `/root/wxpc26-token.txt`、`/root/wxpc26-updater-token.txt`。
**重跑沿用旧 Token**，要换新的删掉这两个文件再跑。

## App 里填

| 设置项 | 值 |
|---|---|
| 服务器地址 | `http://<IP>:8090`，公网换成反代后的 `https://你的域名` |
| API Token | 脚本打印的 32 位 |
| 更新器地址 | `http://<IP>:8090/updater`（公网同域名） |
| 更新器 X-Update-Token | 脚本打印的 40 位 |
| 更新清单（App 自更新） | 默认走 GitHub，不用改 |

## 端口

| 端口 | 用途 | 对外 |
|---|---|---|
| 8088 | 网关本体，内网不鉴权 | 只给内网 |
| 8090 | nginx 门（Token） | 要外网就反代这个 |
| 9099 | 更新器（只给本机 nginx 用） | 不用暴露 |

反代只转发 8090，别把 8088 / 9099 映射出去。

## 自检

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8090/healthz              # 200
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8090/api/Login/List      # 401
curl -s -o /dev/null -w '%{http_code}\n' -H "X-Auth-Token: $(cat /root/wxpc26-token.txt)" http://127.0.0.1:8090/api/Login/List   # 200
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:9099/api/sysinfo          # 200
```
