[English](../README.md) | [简体中文](README-zh.md) | [繁體中文](README-zh-Hant.md) | [Русский](README-ru.md)

# InferCrate

**开源、自托管的本地大语言模型服务器。**

[![构建状态](https://github.com/hwdsl2/infercrate/actions/workflows/main.yml/badge.svg)](https://github.com/hwdsl2/infercrate/actions/workflows/main.yml) &nbsp;[![Docker Pulls](https://raw.githubusercontent.com/hwdsl2/badges/main/img/docker-pulls-ollama-server.svg)](https://hub.docker.com/r/hwdsl2/ollama-server) &nbsp;[![授权协议: MIT](images/license.svg)](https://opensource.org/licenses/MIT)

使用 InferCrate 在自己的硬件上运行本地语言模型。由 [Ollama](https://github.com/ollama/ollama) 驱动，提供原生 Ollama API 和 OpenAI 兼容的 `/v1` API 子集，支持 API 密钥身份验证、模型管理，以及 CPU 或 NVIDIA GPU 部署。

> 本项目原名为 `docker-ollama`，由 [hwdsl2](https://github.com/hwdsl2) 维护。Docker 镜像名称仍为 `hwdsl2/ollama-server`。

**功能特性：**

- **兼容 OpenAI 的 API：** 提供适用于兼容的 OpenAI SDK 和应用的 `/v1` API 子集，同时支持原生 Ollama API。
- **默认安全：** Caddy 对 API 访问强制执行 Bearer Token 认证；首次启动时自动生成 API 密钥，并存储在持久化卷中。
- **预先拉取模型：** 通过 `OLLAMA_MODELS` 环境变量在首次启动时预先拉取模型
- **模型管理：** 通过辅助脚本（`ollama_manage`）管理模型
- **CPU 和 GPU 支持：** 可在 CPU 上运行，或使用 `:cuda` 镜像启用 NVIDIA GPU 加速。
- **轻量级 CPU 镜像：** 基于 Debian Trixie（slim），镜像大小约为 80 MB。
- **自动构建：** 通过 [GitHub Actions](https://github.com/hwdsl2/infercrate/actions) 自动构建和发布

**另提供：** [GatewayCrate](https://github.com/hwdsl2/gatewaycrate/blob/main/docs/README-zh.md)（模型请求路由）、[EmbedCrate](https://github.com/hwdsl2/embedcrate/blob/main/docs/README-zh.md)（文本向量化）和 [Self-Hosted AI Stack](https://github.com/hwdsl2/self-hosted-ai-stack/blob/main/docs/README-zh.md)（语义搜索与问答）。

> 📘 **The Self-Hosted AI Builder’s Guide** 介绍如何配置此服务，并将其与其他自托管 AI 工具集成。 **电子书现价 $0.99**（[Kindle](https://books2read.com/aiguide?store=amazon)、[Google Play](https://books2read.com/aiguide?store=google)） · [平装书](https://books2read.com/aiguide?store=amazon-paperback&format=PAPERBACK)

## 快速开始

**第一步。** 启动 InferCrate：

```bash
docker run \
    --name ollama \
    --restart=always \
    -v ollama-data:/var/lib/ollama \
    -p 11434:11434/tcp \
    -d hwdsl2/ollama-server
```

首次启动时，系统会自动生成 API 密钥并显示在容器日志中。所有 API 请求均需此密钥。

> [!NOTE]
> 对于面向互联网的部署，请使用[反向代理](#使用反向代理)添加 HTTPS。在这种情况下，还需将 `docker run` 命令中的 `-p 11434:11434/tcp` 替换为 `-p 127.0.0.1:11434:11434/tcp`，以防止直接访问未加密的端口。

**第二步。** 获取 API 密钥：

```bash
# 在容器日志中查看密钥
docker logs ollama

# 或获取密钥以在脚本中使用
infer_api_key="$(docker exec ollama ollama_manage --getkey)"
```

API 密钥显示在标有 **InferCrate API key** 的方框中。随时可以通过以下命令重新显示：

```bash
docker exec ollama ollama_manage --showkey
```

**第三步。** 拉取模型：

```bash
docker exec ollama ollama_manage --pull llama3.2:3b
```

**提示：** 要在首次启动时自动拉取一个或多个模型，可在运行容器前设置 `OLLAMA_MODELS`：

```bash
docker run \
    --name ollama \
    --restart=always \
    -v ollama-data:/var/lib/ollama \
    -p 11434:11434/tcp \
    -e OLLAMA_MODELS=llama3.2:3b \
    -d hwdsl2/ollama-server
```

或在 `ollama.env` 文件中添加 `OLLAMA_MODELS=llama3.2:3b`（参见[环境变量](#环境变量)）。

**第四步。** 通过 API 测试：

```bash
infer_api_key="$(docker exec ollama ollama_manage --getkey)"

# 列出模型
curl http://localhost:11434/api/tags \
  -H "Authorization: Bearer $infer_api_key"

# 对话补全（流式）
curl http://localhost:11434/api/chat \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $infer_api_key" \
  -d '{"model": "llama3.2:3b", "messages": [{"role": "user", "content": "你好！"}]}'
```

**注意：** `docker exec` 管理命令（`ollama_manage`）不需要 API 密钥。

要了解有关如何使用此镜像的更多信息，请阅读以下各节。

## 社区

- 📬 [获取项目更新和免费部署指南](https://selfhostedstack.beehiiv.com/subscribe?utm_campaign=ai-zh)（每月 1–2 封邮件；指南为英文 PDF）
- 💬 加入 [r/selfhostedstack](https://www.reddit.com/r/selfhostedstack/) 社区，参与讨论和项目展示
- ⭐ 如果你觉得本项目有用，请为仓库加星——这有助于让更多人发现它。

<details>
<summary>自托管 VPN 和网络项目</summary>

- [Setup IPsec VPN](https://github.com/hwdsl2/setup-ipsec-vpn/blob/master/README-zh.md)
- [Docker 上的 IPsec VPN](https://github.com/hwdsl2/docker-ipsec-vpn-server/blob/master/README-zh.md)
- [WireGuard](https://github.com/hwdsl2/docker-wireguard/blob/main/docs/README-zh.md)
- [OpenVPN](https://github.com/hwdsl2/docker-openvpn/blob/main/docs/README-zh.md)
- [Headscale](https://github.com/hwdsl2/docker-headscale/blob/main/docs/README-zh.md)

</details>

## 系统要求

- 已安装 Docker 的 Linux 服务器（本地或云端）
- 足够的磁盘空间用于存储模型（3B 模型 ≈ 2GB，7B 模型 ≈ 4–5GB，14B+ 模型 ≈ 8–10GB+）
- 足够的内存以运行模型（3B 模型 ≈ 2–4GB，7B 模型 ≈ 6–8GB，14B+ 模型 ≈ 12–16GB+）
- TCP 端口 11434（或您配置的端口）需可访问

**GPU 加速（`:cuda` 镜像）要求：**

- 支持 CUDA 的 NVIDIA GPU
- 主机已安装 [NVIDIA 驱动](https://www.nvidia.com/en-us/drivers/) 575.57.08+（Linux）或 576.57+（Windows）
- 已安装 [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html)
- `:cuda` 镜像仅支持 `linux/amd64`

## 下载

从 [Docker Hub 镜像仓库](https://hub.docker.com/r/hwdsl2/ollama-server/)获取可信构建版本：

```bash
docker pull hwdsl2/ollama-server
```

GPU 支持版本：

```bash
docker pull hwdsl2/ollama-server:cuda
```

或者从 [Quay.io](https://quay.io/repository/hwdsl2/ollama-server) 下载：

```bash
docker pull quay.io/hwdsl2/ollama-server
docker image tag quay.io/hwdsl2/ollama-server hwdsl2/ollama-server
```

支持平台：`linux/amd64` 和 `linux/arm64`。`:cuda` 标签仅支持 `linux/amd64`。

## 环境变量

所有变量均为可选。如果未设置，将自动使用安全默认值。

此 Docker 镜像使用以下变量，可在 `env` 文件中声明（参见[示例](../ollama.env.example)）：

| 变量 | 说明 | 默认值 |
|---|---|---|
| `OLLAMA_API_KEY` | 用于认证请求的 API 密钥（未设置时自动生成） | 自动生成 |
| `OLLAMA_PORT` | API 的 TCP 端口（1–65535） | `11434` |
| `OLLAMA_HOST` | 在启动信息和 `--showkey` 输出中显示的主机名或 IP | 自动检测 |
| `OLLAMA_DEBUG` | 设置为 `1` 以启用详细调试日志 | *(未设置)* |
| `OLLAMA_MODELS` | 首次启动时拉取的模型（逗号分隔），例如 `llama3.2:3b,qwen2.5:7b` | *(未设置)* |
| `OLLAMA_MAX_LOADED_MODELS` | 同时保持加载在内存中的最大模型数 | *(Ollama 默认)* |
| `OLLAMA_NUM_PARALLEL` | 每个模型的并行请求槽数 | *(Ollama 默认)* |
| `OLLAMA_CONTEXT_LENGTH` | 默认上下文窗口大小（token 数） | *(Ollama 默认)* |
| `OLLAMA_DISABLE_USAGE_COUNTS` | 设为 `1` 可禁用匿名聚合使用计数。 | *（未设置）* |

**注意：** 在 `env` 文件中，您可以将值用单引号括起来，例如 `VAR='value'`。不要在 `=` 两侧添加空格。如果您更改了 `OLLAMA_PORT`，请相应地更新 `docker run` 命令中的 `-p` 标志。

使用 `env` 文件的示例：

```bash
cp ollama.env.example ollama.env
# 编辑 ollama.env 并设置您的值，然后：
docker run \
    --name ollama \
    --restart=always \
    -v ollama-data:/var/lib/ollama \
    -v ./ollama.env:/ollama.env:ro \
    -p 11434:11434/tcp \
    -d hwdsl2/ollama-server
```

<a id="secret-files"></a>

## 密钥文件

可通过 `OLLAMA_API_KEY_FILE` 从挂载文件读取 API 密钥。未设置这些输入时，现有配置保持不变。

请使用兼容镜像及可读、非空的文件。对应的直接变量必须完全不设置，包括容器配置或挂载 env 文件中的空赋值。请参阅[Compose 示例](examples/compose.secrets.yml)，并在更改凭据来源前展开下方的说明。

现有持久化和共享凭据副本仍会使用；请限制访问并将这些副本纳入备份。

<details>
<summary>设置、轮换与回滚</summary>

**设置**

挂载 env 文件保持原有优先级。若同时设置对应的直接变量和文件输入（即使直接变量为空），或指定空路径、无效文件，启动会在写入凭据或配置之前终止。

注：若对应直接变量来自 `-e` 或 Compose `environment`，请移除该赋值并重建容器。另一种做法是删除绑定挂载的 `ollama.env` 中的直接赋值，在对应 `_FILE` 变量的赋值前加入相应的 `unset` 命令（例如 `unset OLLAMA_API_KEY`），确认容器能看到更新后的文件后重启。此命令适用于由 shell 读取执行的绑定挂载文件；Docker `--env-file` 和 Compose `env_file` 不会执行 shell 命令。容器配置中的旧凭据仍会保留，直到重建容器。

文件必须可读、非空且为普通文件；允许指向普通文件的符号链接，路径可含空格。仅移除末尾的 LF/CRLF 序列；拒绝内部换行、单独 CR、NUL 及其他控制字符。Bearer 令牌仅允许 ASCII 字母、数字及 `-._~+/`，末尾可带 `=` 填充。不会更改源文件权限或所有者。

使用[可选 Compose secret 覆盖文件](examples/compose.secrets.yml)，显式设置 `SECRET_FILE_IMAGE` 为兼容镜像、`SECRET_FILE_PATH` 为主机密钥路径，并移除直接密钥赋值。先合并现有 Compose 文件运行 `config`，检查后仅重建受影响的服务，保留项目名和数据卷。旧镜像可能忽略新输入；可选的本地 CPU 构建方法见[英文说明](../README.md#secret-files)。CUDA 部署请使用匹配的 CUDA 构建镜像和原有 CUDA Compose 文件。

**凭据存储**

主密钥仍会写入现有的持久化或共享密钥文件及生成配置。请限制访问并备份这些副本。文件输入不提供加密，也不保证密钥不会出现在进程环境、参数或上游状态中。

不含密钥的 `.api_key.file-source` 标记使管理命令在文件模式下优先读取启动时生效的已保存密钥，即使 exec 仍继承旧容器变量。启动时会原子替换此标记，退出文件模式时将其清除。

**轮换与回滚**

轮换在启动时生效。确认容器能看到新内容后重启，并更新相关客户端使用的凭据；容器环境配置或挂载变更需要重建容器。原子替换主机绑定文件可能保留旧 inode，此时需重建受影响的容器。降级前先配置旧镜像支持的直接或已保存凭据，并验证正确、错误和缺失凭据的受保护请求。保留数据卷和备份。

**兼容性**

CI 已对所测镜像变体完成镜像构建、认证及独立 Docker Compose 密钥挂载检查。未验证 Podman、rootless 模式（容器引擎以普通用户身份运行）、Podman Compose、Swarm、Kubernetes 或 GPU 加速。

</details>

## 模型管理

使用 `docker exec` 通过 `ollama_manage` 辅助脚本管理模型。模型存储在 Docker 卷中，在容器重启后仍然保留。

**列出已下载的模型：**

```bash
docker exec ollama ollama_manage --listmodels
```

**拉取模型：**

```bash
# 小型、快速的模型（推荐入门使用）
docker exec ollama ollama_manage --pull llama3.2:3b
docker exec ollama ollama_manage --pull qwen2.5:7b

# 大型模型（需要更多内存/显存）
docker exec ollama ollama_manage --pull mistral:7b
docker exec ollama ollama_manage --pull phi4:14b
docker exec ollama ollama_manage --pull gemma3:12b
```

**删除模型：**

```bash
docker exec ollama ollama_manage --remove llama3.2:3b
```

**显示运行中的模型和内存使用情况：**

```bash
docker exec ollama ollama_manage --status
```

**更新所有模型**（重新拉取最新版本）：

```bash
docker exec ollama ollama_manage --update
```

**显示 API 密钥：**

```bash
docker exec ollama ollama_manage --showkey
```

**获取 API 密钥**（机器可读，用于脚本）：

```bash
infer_api_key="$(docker exec ollama ollama_manage --getkey)"
```

**在首次启动时拉取模型**，在 `env` 文件中使用 `OLLAMA_MODELS` 变量：

```
OLLAMA_MODELS=llama3.2:3b,qwen2.5:7b
```

## 使用 API

所有 API 请求均需 Bearer Token。首先获取 API 密钥：

```bash
infer_api_key="$(docker exec ollama ollama_manage --getkey)"
```

**Ollama API：**

```bash
# 列出模型
curl http://localhost:11434/api/tags \
  -H "Authorization: Bearer $infer_api_key"

# 生成（流式）
curl http://localhost:11434/api/generate \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $infer_api_key" \
  -d '{"model": "llama3.2:3b", "prompt": "天空为什么是蓝色的？"}'

# 对话补全（流式）
curl http://localhost:11434/api/chat \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $infer_api_key" \
  -d '{"model": "llama3.2:3b", "messages": [{"role": "user", "content": "你好！"}]}'
```

**OpenAI 兼容 API**（Ollama `/v1` 子集；适用于兼容的 OpenAI SDK 和应用工作流）：

```bash
curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $infer_api_key" \
  -d '{"model": "llama3.2:3b", "messages": [{"role": "user", "content": "你好！"}]}'
```

**Python（OpenAI SDK）：**

```python
from openai import OpenAI

client = OpenAI(
    api_key="<你的API密钥>",
    base_url="http://localhost:11434/v1",
)

response = client.chat.completions.create(
    model="llama3.2:3b",
    messages=[{"role": "user", "content": "你好！"}],
)
print(response.choices[0].message.content)
```

## 持久化数据

所有服务器数据存储在 Docker 卷中（容器内的 `/var/lib/ollama`）：

```
/var/lib/ollama/
├── models/           # 已下载的模型文件
├── .api_key          # API 密钥（自动生成，或从 OLLAMA_API_KEY 同步）
├── .initialized      # 首次运行标记
├── .port             # 保存的端口（供 ollama_manage 使用）
└── .Caddyfile        # 生成的 Caddy 配置（认证代理）
```

备份 Docker 卷以保留您的模型和 API 密钥。

## 使用 docker-compose

```bash
cp ollama.env.example ollama.env
# 编辑 ollama.env 并设置您的值，然后：
docker compose up -d
docker logs ollama
```

`docker-compose.yml` 示例（已包含）：

```yaml
services:
  ollama:
    image: hwdsl2/ollama-server
    container_name: ollama
    restart: always
    ports:
      - "11434:11434/tcp"  # For a host-based reverse proxy, change to "127.0.0.1:11434:11434/tcp"
    volumes:
      - ollama-data:/var/lib/ollama
      - ./ollama.env:/ollama.env:ro

volumes:
  ollama-data:
    name: ollama-data
```

> [!NOTE]
> 对于面向互联网的部署，请使用[反向代理](#使用反向代理)添加 HTTPS。在这种情况下，还需将 `docker-compose.yml` 中的 `"11434:11434/tcp"` 改为 `"127.0.0.1:11434:11434/tcp"`，以防止直接访问未加密的端口。

### GPU 加速（CUDA）

使用 `docker-compose.cuda.yml` 以 NVIDIA GPU 支持运行：

```bash
docker compose -f docker-compose.cuda.yml up -d
```

**要求：** NVIDIA GPU、[NVIDIA 驱动](https://www.nvidia.com/en-us/drivers/) 575.57.08+（Linux）或 576.57+（Windows），以及主机上已安装 [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html)。`:cuda` 镜像仅支持 `linux/amd64`。

## 使用反向代理

如需面向公网部署，可在 Ollama 前置反向代理处理 HTTPS 终止。在本地或可信网络中使用无需 HTTPS，但将 API 端点暴露在公网时建议启用 HTTPS。

从反向代理访问 Ollama 容器时使用以下地址之一：

- **`ollama:11434`** — 如果反向代理作为容器运行在与 Ollama **同一 Docker 网络**中（例如定义在同一 `docker-compose.yml` 中）。
- **`127.0.0.1:11434`** — 如果反向代理运行在**主机上**且端口 `11434` 已发布（默认 `docker-compose.yml` 会发布该端口）。

**注意：** `Authorization: Bearer` 头会自动通过反向代理传递，无需特殊配置。

**使用 [Caddy](https://caddyserver.com/docs/)（[Docker 镜像](https://hub.docker.com/_/caddy)）的示例**（自动 Let's Encrypt TLS，反向代理在同一 Docker 网络中）：

`Caddyfile`：
```
ollama.example.com {
  reverse_proxy ollama:11434
}
```

**使用 nginx 的示例**（反向代理运行在主机上）：

```nginx
server {
    listen 443 ssl;
    server_name ollama.example.com;

    ssl_certificate     /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;

    location / {
        proxy_pass         http://127.0.0.1:11434;
        proxy_set_header   Host $host;
        proxy_set_header   X-Real-IP $remote_addr;
        proxy_set_header   X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header   X-Forwarded-Proto $scheme;
        proxy_http_version 1.1;       # 流式响应所需
        proxy_read_timeout 300s;
        proxy_buffering    off;
    }
}
```

设置反向代理后，在 `env` 文件中设置 `OLLAMA_HOST=ollama.example.com`，以便在启动日志和 `ollama_manage --showkey` 输出中显示正确的端点 URL。

## 更新 Docker 镜像

要更新 Docker 镜像和容器：

```bash
docker pull hwdsl2/ollama-server
docker rm -f ollama
# 然后使用相同的卷重新运行快速开始中的 docker run 命令。
```

您下载的模型保存在 `ollama-data` 卷中。

## 与其他 AI 服务配合使用

Ollama 可作为更广泛的自托管 AI 设置中的本地 LLM 服务。

如需完整和轻量级 Docker Compose 技术栈、手动 `docker run` 示例，以及结合 SpeakCrate、EmbedCrate、GatewayCrate、InferCrate、ParseCrate 和 UplinkCrate 的语音/RAG/MCP 流水线示例，请参阅 [Self-Hosted AI Stack](https://github.com/hwdsl2/self-hosted-ai-stack/blob/main/docs/README-zh.md)。

**相关 AI 服务：**

- **语音：** [ScribeCrate](https://github.com/hwdsl2/scribecrate/blob/main/docs/README-zh.md)、[SpeakCrate](https://github.com/hwdsl2/speakcrate/blob/main/docs/README-zh.md)
- **文档与检索：** [ParseCrate](https://github.com/hwdsl2/parsecrate/blob/main/docs/README-zh.md)、[EmbedCrate](https://github.com/hwdsl2/embedcrate/blob/main/docs/README-zh.md)
- **模型与网关：** [GatewayCrate](https://github.com/hwdsl2/gatewaycrate/blob/main/docs/README-zh.md)、[UplinkCrate](https://github.com/hwdsl2/uplinkcrate/blob/main/docs/README-zh.md)

**将 Ollama 连接到 LiteLLM：**

```bash
# 在 docker-litellm 中，将 Ollama 添加为模型提供商：
docker exec litellm litellm_manage \
  --addmodel ollama/llama3.2:3b \
  --base-url http://ollama:11434
```

## 使用计数

此镜像使用公开的 GitHub Release 资源下载次数进行匿名聚合使用计数。计数是近似值，不代表唯一用户或活跃安装。镜像不会发送遥测负载，也不会使用私有收集器。仅当服务器成功启动且挂载了 `/var/lib/ollama` 卷后，才会以尽力而为方式计数；当该持久化安装首次运行不同镜像构建时，也会再次计数。要退出，请设置 `OLLAMA_DISABLE_USAGE_COUNTS=1`。

## 技术细节

- 基础镜像：`:latest` 使用 `debian:trixie-slim`；`:cuda` 使用 `nvidia/cuda`
- 镜像大小：约 80MB（CPU）/ 约 1.8GB（CUDA）
- Ollama：最新版本，以静态二进制文件安装
- 认证代理：[Caddy](https://caddyserver.com)（始终启用，强制执行 Bearer Token 认证）
- 数据目录：`/var/lib/ollama`（Docker 卷）
- 模型存储：卷内的 `/var/lib/ollama/models`
- Ollama API：`http://localhost:11434`（或您配置的端口）
- OpenAI 兼容 API：`http://localhost:11434/v1`

## 许可协议

**注意：** 预构建镜像中的软件组件（如 Ollama、Caddy 及其依赖项）遵循其各自版权持有者选择的许可证。与任何预构建镜像的使用一样，镜像用户有责任确保对此镜像的任何使用均符合其中包含的所有软件的相关许可证。

版权所有 (C) 2026 Lin Song   
本作品基于 [MIT 许可证](https://opensource.org/licenses/MIT)授权。

**Ollama** 版权所有 (C) 2023 Ollama，基于 [MIT 许可证](https://github.com/ollama/ollama/blob/main/LICENSE)分发。

**Caddy** 版权所有 (C) 2015 Matthew Holt 和 Caddy 作者，基于 [Apache 许可证 2.0](https://github.com/caddyserver/caddy/blob/master/LICENSE) 分发。

本项目是 Ollama 的独立 Docker 配置，与 Ollama 没有任何关联、背书或赞助关系。
