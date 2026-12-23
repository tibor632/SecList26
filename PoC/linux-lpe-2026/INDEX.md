# Linux 2026 LPE — 完整链接索引

本索引是《2026 年 Linux 内核 LPE 技术综述》的配套资源,收录每个 CVE 的**官方披露、技术分析、公开 PoC 仓库、修复信息与新闻**。按 CVE / 类别组织。持续维护。

> 跟踪与工具包:Wisconsin 2026 Linux LPE 跟踪表 / lpe-toolkit / page-cache-corruption-lpes(见文末)。

---

## Copy Fail — CVE-2026-31431

> ✅ 已收录本仓库 `pocs/CVE-2026-31431-copy-fail/`(官方 PoC)

AF_ALG `authencesn` 逻辑缺陷 + splice → 可控 4 字节 page-cache 写 → 污染 SUID 二进制(root)。自 2017 年起影响,无竞态、100% 可靠,已进 CISA KEV,容器逃逸相关。

- **官方披露**:https://copy.fail/
- **技术分析**:Tevora https://www.tevora.com/threat-blog/local-privilege-escalation-in-the-linux-kernel/
- **技术分析**:VulnCheck 系列 https://www.vulncheck.com/blog/copy-fails-descendants-recent-linux-lpes
- **PoC / Exp**:
  - https://github.com/theori-io/copy-fail-CVE-2026-31431
  - https://github.com/rootsecdev/cve_2026_31431
  - https://github.com/4xura/CVE-2026-31431-Copy-Fail
  - https://github.com/tgies/copy-fail-c
  - https://github.com/Smarttfoxx/copyfail
  - https://github.com/rvizx/CVE-2026-31431
- **修复**:主线 commit `a664bf3d603d`(回退 2017 年 algif_aead 原地优化)
- **缓解**:禁用 `algif_aead` 模块 / seccomp 阻断 AF_ALG

## Dirty Frag — CVE-2026-43284 + CVE-2026-43500

> ✅ 已收录本仓库 `pocs/CVE-2026-43284-43500-dirty-frag/`(官方 PoC)

xfrm-ESP(43284,需 userns)+ RxRPC(43500,免 userns)双 page-cache 写原语链。确定性逻辑 bug、无竞态、成功率高。

- **官方 PoC**:https://github.com/V4bel/dirtyfrag
- **新手向**:https://github.com/ChernStepanov/DirtyFrag-for-dummies
- **writeup**:V4bel 官方(仓库内 `assets/write-up.md`)
- **新闻**:Help Net Security、BleepingComputer
- **修复**:两 CVE 均已上游修复(43284: `f4c50a4034e6`;43500: `aa54b1d27fe0`)
- **缓解**:禁用 `esp4 esp6 rxrpc` 模块 + `echo 3 > /proc/sys/vm/drop_caches`

## Fragnesia — CVE-2026-46300

> ✅ 已收录本仓库 `pocs/CVE-2026-46300-fragnesia/`(社区 PoC,未验证)

Dirty Frag 家族变种(ESP-in-TCP 等),page-cache 写。与 Dirty Frag 同类,模块级缓解有效。

- **分析**:Wiz / Infosecurity Magazine、NEXVEIL
- **PoC**:公开 PoC(Bowling / V12 相关披露),多仓库引用 Dirty Frag 系列

## DirtyClone — CVE-2026-43503

> ✅ 已收录本仓库 `pocs/CVE-2026-43503-dirty-clone/`(社区 PoC,未验证)

skb clone / frag flag 传播失败 → page-cache 污染。Dirty Frag 后续变种。

- **分析**:JFrog walkthrough + PoC,SC Media、CSA 笔记
- **PoC**:page-cache-corruption 系列仓库(见文末工具包)

## pedit COW — CVE-2026-46331

> ✅ 已收录本仓库 `pocs/CVE-2026-46331-pedit-cow/`(官方 PoC)

net/sched `act_pedit` 部分 COW 失败 → page-cache 越界写 → 污染 `/bin/su` 等。经 unprivileged userns 获取 `CAP_NET_ADMIN`。影响 RHEL/Debian/Ubuntu 等。

- **官方公开 PoC**:https://github.com/sgkdev/packet_edit_meme
- **分析**:Hoplon / Cyberpress / byteiota 等

## RefluXFS — CVE-2026-64600

XFS reflink COW 竞态 + O_DIRECT → **块层覆盖任意可读文件**(/etc/passwd、SUID)。修改持久化、无内核日志,SELinux Enforcing 下仍可利用。估计全球超 1640 万台受影响。

- **官方分析**:Qualys https://blog.qualys.com/vulnerabilities-threat-research/2026/07/22/refluxfs-a-linux-kernel-local-privilege-escalation-to-root-in-xfs-cve-2026-64600
- **oss-security 披露**:https://seclists.org/oss-sec/2026/q3/214
- **新闻**:BleepingComputer
- **PoC**:Qualys 演示视频(无完整公开代码);Red Hat tracker 有公开 PoC 引用;❌ 无公开可用 exploit
- **修复**:内核补丁已发布(RHSA/ELSA/ALSA/RLSA/FEDORA 等),**必须重启**
- **缓解**:无可靠临时缓解;紧急打补丁 + 完整重启

## CVE-2026-46333 — ptrace 路径提权

> ✅ 已收录本仓库 `pocs/CVE-2026-46333-ptrace/`(社区 PoC,未验证)

`__ptrace_may_access()` 逻辑缺陷 + `pidfd_getfd()` → 捕获退出特权进程的 FD/认证通道。可致凭据泄露(chage/ssh-keysign)或 root 命令执行(pkexec/accounts-daemon)。

- **官方分析**:Qualys https://blog.qualys.com/vulnerabilities-threat-research/2026/05/20/cve-2026-46333-local-root-privilege-escalation-and-credential-disclosure-in-the-linux-kernel-ptrace-path
- **完整细节**:https://cdn2.qualys.com/advisory/2026/05/20/cve-2026-46333-ptrace.txt
- **PoC**:Qualys 多个 PoC 示例(博客)
- **缓解**:`kernel.yama.ptrace_scope=2`;根治靠内核补丁

## CVE-2026-53264 — net/sched tc_action 竞态 UAF

net/sched tc_action 竞态 UAF → root(需 userns 等条件)。AI 辅助审计发现,针对 CentOS Stream 等测试成功。

- **分析**:STAR Labs / Corgea / The Hacker News
- **PoC**:STAR Labs 公开 exploit writeup + 代码

## 其他

- **PinTheft**(RDS + io_uring,Arch 默认为主):V12 / 工具包仓库,见跟踪器
- **CVE-2026-46215**(DRM GEM UAF)
- **CVE-2026-23111**(nftables UAF)
- **CVE-2026-43456**(bonding 类型混淆)
- **Bad Epoll**
- **Januscape**(KVM)
- **OVSwrap(CVE-2026-64531)**:本公众号已单独分析(OVS `nla_len` 回绕)

---

## 综合跟踪器 & 工具包

- **Wisconsin 2026 Linux LPE 跟踪表**:https://kb.wisc.edu/tcd/161417
- **多漏洞 LPE 工具包**:https://github.com/portbuster1337/lpe-toolkit
- **page-cache 系列**:https://github.com/rjt-gupta/page-cache-corruption-lpes

---

*本索引随公开信息持续更新;PoC 链接均来自公开 GitHub 仓库,仅供安全研究、漏洞验证与防御性测试使用。*
