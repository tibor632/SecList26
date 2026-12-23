# linux-lpe-2026 — 2026 年 Linux 内核本地提权漏洞资料仓库

2026 年 Linux 内核 LPE 的**技术综述 + 完整链接索引**。

## 内容

| 文件 | 说明 |
|---|---|
| `linux-lpe-2026-roundup.md` | **技术综述文章**:按漏洞类别拆解 2026 年主要 LPE(可发布至公众号) |
| `INDEX.md` | **完整索引**:每个 CVE 的官方披露 / 技术分析 / 公开 PoC 仓库 / 修复 / 新闻 |
| `pocs/` | **公开 PoC 收录**:官方 + 高 star 社区 PoC,按 CVE 组织(见 `pocs/README.md`) |

## 覆盖的漏洞(CVE / 类别)

- **page-cache 写原语家族(Dirty 家族)**:
  - Copy Fail(CVE-2026-31431)——AF_ALG + splice,4 字节 page-cache 写,已进 CISA KEV
  - Dirty Frag(CVE-2026-43284 + 43500)——xfrm-ESP + RxRPC 双原语
  - Fragnesia(CVE-2026-46300)——Dirty Frag 变种
  - DirtyClone(CVE-2026-43503)——skb clone flag 传播失败
  - pedit COW(CVE-2026-46331)——act_pedit 部分 COW 失败
  - RefluXFS(CVE-2026-64600)——XFS reflink COW 竞态,块层覆盖,1640 万+ 系统
- **网络子系统 UAF / 竞态(userns + CAP_NET_ADMIN)**:
  - CVE-2026-53264(tc_action UAF)、CVE-2026-43456(bonding)、CVE-2026-23111(nftables)、OVSwrap
- **访问控制逻辑缺陷**:
  - CVE-2026-46333(ptrace 路径提权)
- **其他**:PinTheft、CVE-2026-46215、Bad Epoll、Januscape(KVM)等

## 一句话要点

- 2026 年最大的主题是 **page-cache 写原语**——从内存层(Copy Fail/Dirty Frag)打到文件系统分配层(RefluXFS),污染 SUID 二进制提权;
- **RefluXFS** 最重:SELinux/kernel lockdown/容器隔离全部无效、修改持久化、无日志、无临时缓解,只能打补丁 + 重启;
- **userns + CAP_NET_ADMIN** 已成为网络子系统 LPE 的标准入口,禁用 unprivileged userns 是最高性价比的单一缓解;
- 多个漏洞已进 CISA KEV / Metasploit,公开 PoC 传播速度远超企业补丁周期。

## License

MIT(本仓库原创内容;各 PoC 链接归属原作者)。
