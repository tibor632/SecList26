# pocs/ — 2026 Linux LPE 公开 PoC 收录

本目录收录 2026 年 Linux 本地提权漏洞的公开 PoC,按 CVE 组织。每个子目录**保留原作者的全部文件与署名**。

## 收录原则

- **官方 PoC**:漏洞发现者本人发布的 PoC,可信度最高。
- **社区 PoC**:安全社区公开、star 数最高且代码为真实 exploit 的仓库;`未经真机验证`,使用前请自行评估与适配目标发行版/内核。

## 目录清单

| 子目录 | CVE | 漏洞 | 来源 | 类型 |
|---|---|---|---|---|
| `CVE-2026-31431-copy-fail/` | CVE-2026-31431 | Copy Fail | theori-io / copy-fail-CVE-2026-31431 | 官方 |
| `CVE-2026-43284-43500-dirty-frag/` | 43284 + 43500 | Dirty Frag | V4bel / dirtyfrag | 官方 |
| `CVE-2026-46331-pedit-cow/` | CVE-2026-46331 | pedit COW | sgkdev / packet_edit_meme | 官方 |
| `CVE-2026-43503-dirty-clone/` | CVE-2026-43503 | DirtyClone | 0xBlackash / CVE-2026-43503 | 社区 |
| `CVE-2026-46300-fragnesia/` | CVE-2026-46300 | Fragnesia | 0xBlackash / CVE-2026-46300 | 社区 |
| `CVE-2026-46333-ptrace/` | CVE-2026-46333 | ptrace 路径提权 | 0xBlackash / CVE-2026-46333 | 社区 |

**未收录**(无公开可用 PoC):
- **RefluXFS(CVE-2026-64600)**:Qualys 仅发布演示视频,无完整公开代码(网上有"检测脚本",非 exploit);
- **CVE-2026-53264(tc_action UAF)**:STAR Labs 公开 writeup,无权威公共 PoC 仓库;
- **PinTheft**:公开仓库均低 star/零散,无权威版本。

## ⚠️ 免责声明

- 仅供安全研究、漏洞验证与防御性测试使用,**请在可销毁的虚拟机/容器中运行**。
- 各子目录 PoC 版权归原作者所有;多数 PoC 仓库未声明明确 LICENSE,本目录仅作**研究分发镜像**,不构成再许可。
- **收录不代表已验证可用**:社区 PoC 可能仅针对特定内核/发行版,可能需要适配。
