# LightRAG + llama.cpp

本目录是一个自包含的本地 RAG 项目，安装位置：`D:\_APP\agent-tool-lightrag`。

```text
Pi / HTTP 客户端 / WebUI
        │  HTTP 127.0.0.1:9621
        ▼
LightRAG Server 1.5.8（Python venv）
  ├─ LLM：opencode-go / glm-5.3-flash（远程，不占本机显卡）
  └─ Embedding：llama-server.exe 127.0.0.1:8080/v1
                   └─ models\Qwen3-Embedding-0.6B-Q8_0.gguf
```

不使用 Ollama、Docker、Dify、GPUStack。

仓库地址：<https://github.com/Zzz210s/agent-tool-lightrag>

## 从仓库安装

仓库只跟踪脚本、配置模板和文档；`.venv\`、`llama.cpp\`、`models\`、`data\`、`logs\` 和 `.env` 由 `.gitignore` 排除。全新克隆后：

```powershell
git clone https://github.com/Zzz210s/agent-tool-lightrag.git
cd agent-tool-lightrag
Copy-Item .env.example .env

python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

然后准备运行组件：

1. **llama.cpp**：从 [llama.cpp b13710 release](https://github.com/ggml-org/llama.cpp/releases/tag/b13710) 下载 `llama-b13710-bin-win-vulkan-x64.zip`，解压到 `llama.cpp\`，确保 `llama.cpp\llama-server.exe` 存在。
2. **Embedding 模型**：从 [Qwen3-Embedding-0.6B-GGUF](https://huggingface.co/Qwen/Qwen3-Embedding-0.6B-GGUF) 下载 `Qwen3-Embedding-0.6B-Q8_0.gguf` 放到 `models\`；文件大小约 610MB，SHA256 应与下方一致。
3. **LLM API Key**：设置环境变量 `LLM_BINDING_API_KEY`，或使用 Pi 的 `~/.pi/agent/auth.json` 中 `opencode-go.key`（`run_lightrag.py` 会自动读取）。
4. 如 llama.cpp 启动报 `0xc0000005`，请安装/更新 VC++ 运行库至 14.51.36247.0 或更新版本，或将兼容的 `msvcp140.dll`、`vcruntime140.dll`、`vcruntime140_1.dll` 放到 `llama.cpp\` 下。

## 目录

| 路径 | 内容 |
| --- | --- |
| `.env` | 本地 LightRAG 配置（模板见 `.env.example`）；API Key 不保存在这里 |
| `.venv\` | Python 3.13.17 虚拟环境，含 `lightrag-hku[api]==1.5.8` 和依赖（不提交 Git） |
| `llama.cpp\` | llama.cpp `b13710` Windows Vulkan x64，约 79MB（不提交 Git） |
| `models\` | `Qwen3-Embedding-0.6B-Q8_0.gguf`（约 610MB，SHA256 `06507c7b42688469c4e7298b0a1e16deff06caf291cf0a5b278c308249c3e439`；不提交 Git） |
| `run_lightrag.py` | 启动包装器：从 Pi 的 `auth.json` 读取 OpenCode Key，并为 `opencode.ai` 请求补充必需请求头 |
| `start.ps1` / `stop.ps1` | 启动/停止整个项目 |
| `start.cmd` / `stop.cmd` | 双击或 CMD 入口 |
| `data\rag_storage\` | LightRAG 图谱、向量和 KV 存储（初始为空） |
| `data\inputs\` | 可选的待摄入原始文档 |
| `logs\` | 运行日志和 PID 文件 |

## 使用

在 CMD 中执行：

```bat
cd /d D:\_APP\agent-tool-lightrag
start.cmd
```

或 PowerShell：

```powershell
cd D:\_APP\agent-tool-lightrag
.\start.ps1
```

启动完成后访问：<http://127.0.0.1:9621>

打开 WebUI（启动后自动打开浏览器）：

```powershell
.\start.ps1 -OpenWebUI
```

停止：

```bat
stop.cmd
```

`start.ps1` 会先确保 llama.cpp embedding 服务（8080）健康，再启动 LightRAG（9621）；两个端口已监听则直接复用。如果 8080 或 9621 被其他程序占用会报错而不是误连。

## 配置说明

- **LLM**：`https://opencode.ai/inference/go/openai/v1`，模型 `glm-5.3-flash`。Key 优先读环境变量 `LLM_BINDING_API_KEY`，否则由 `run_lightrag.py` 从 `C:\Users\23652\.pi\agent\auth.json` 的 `opencode-go.key` 读取。
- **OpenCode 请求头**：OpenCode Go 要求 `x-opencode-session`，并拒绝默认 Python User-Agent。`run_lightrag.py` 仅对 `base_url` 含 `opencode.ai` 的客户端补充 `User-Agent: opencode/1.0` 与 `x-opencode-session: lightrag-local`。可通过环境变量 `OPENCODE_USER_AGENT`、`OPENCODE_SESSION_ID` 覆盖。
- **Embedding**：LightRAG 使用 `openai` binding 指向本地 `http://127.0.0.1:8080/v1`。`EMBEDDING_ASYMMETRIC=true` 时为 Qwen3-Embedding 查询加官方指令前缀，文档使用 `NO_PREFIX`；`EMBEDDING_USE_BASE64=false` 使用 float 向量，避免 OpenAI 兼容实现差异。
- **端口与路径**：只监听 `127.0.0.1`；存储路径相对项目根目录的 `data/rag_storage`；`data/` 目录不依赖旧目录。

## API 快速示例

写入文本：

```powershell
$body = @{ text = '要入库的文本...'; file_source = 'demo.md' } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri 'http://127.0.0.1:9621/documents/text' -ContentType 'application/json' -Body $body
```

查询：

```powershell
$body = @{ query = '你的问题'; mode = 'hybrid' } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri 'http://127.0.0.1:9621/query' -ContentType 'application/json' -Body $body
```

常用接口：`GET /health`、`POST /documents/text`、`POST /query`、WebUI `/`；其余入库/文档状态接口以 `http://127.0.0.1:9621/docs` 中的 OpenAPI 为准。

## 兼容性说明

本机旧的 `MSVCP140.dll` 版本是 `14.0.24215.1`，会导致 llama.cpp `b13710` 在加载模型时 `0xc0000005` 崩溃。`llama.cpp\` 中已随项目放置兼容的 VC++ 运行库（`msvcp140.dll`、`vcruntime140.dll`、`vcruntime140_1.dll`，版本 `14.51.36247.0`）。**不要删除 `llama.cpp\` 下的这些 DLL**，否则可能无法启动 embedding 服务。

## 已验证项

- llama-server 加载 GGUF 成功，`/v1/embeddings` 返回 1024 维单位向量；
- LightRAG 以 `core_version=1.5.8` 启动，`/health` 返回 200；
- 写入 `smoke-test.md` 后 `hybrid` 查询正确召回（默认端口 9621、负责人张伟、备份时间每周五下午），`references` 含有测试文件名；
- 测试文档、临时压缩包、测试目录和运行日志已清理，当前存储为空；首次启动会按需初始化存储。

## 注意

- 本项目只服务本机回环地址，未启用认证；不要直接暴露 9621 到公网或局域网。
- 运行期间会占用 8080（llama-server）和 9621（LightRAG）两个端口。
