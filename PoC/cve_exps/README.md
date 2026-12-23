# 0day / nDay Unauthenticated RCE Exploit Collection

A curated set of self-written PoCs / exploits and isolated-environment verification records for recently
disclosed **0day / nDay unauthenticated Remote Code Execution (RCE)** vulnerabilities. Covers **30+
vulnerabilities**, all verified in disposable Docker containers / virtualized environments, with
**fixed-version retests** where possible.

> ⚠️ **Legal & Compliance Notice**
> All scripts in this repository are for **authorized** security assessments, vulnerability research, and
> defensive validation only. Testing any system without authorization is illegal; you are solely
> responsible for your use. Tools marked `B` (may cause instability / DoS) must first be validated in a
> disposable environment.

---

## Table of Contents

- [Quick Start](#quick-start)
- [Common Conventions](#common-conventions)
- [Verification Levels](#verification-levels)
- [Vulnerability Index](#vulnerability-index)
- [Repository Layout](#repository-layout)
- [Changelog](#changelog)
- [References & Compliance](#references--compliance)

## Quick Start

Most Python scripts share a unified entry point:

```text
python3 exp.py [mode] [url or file] [-o output.json] [other options]
```

Minimal examples (see each directory's README for per-vulnerability parameters):

```bash
# Vulnerability probe (non-destructive)
python3 exp.py check http://127.0.0.1:8500

# Exploit + command execution
python3 exp.py exploit http://127.0.0.1:8500 --cmd 'id; whoami'

# Batch scan (CSV/txt; columns: url / target / host + port)
python3 exp.py check targets.txt -o result.json --threads 4
```

Non-Python scripts (Node.js / Shell / JSON payloads) and their dependencies are documented in each
directory's README, e.g. `freepbx-ucp-cve-2026-73665` (`node l1_runner.js`),
`openchoreo-cve-2026-73843` (`node exec_client.js`).

## Common Conventions

- `mode`: `check` (non-destructive) or `exploit`; some scripts keep subcommands
  (e.g. Metabase `check/poc/hijack/extract/exploit`, Cisco `probe/attack`, Adobe `fingerprint/enumerate/deliver`).
- `url or file`: a single target URL, or a CSV/txt file (auto-detected as batch; CSV columns
  `url` / `target` / `host` + `port`).
- `-o/--output`: JSON result output.
- `--threads N`: concurrent targets (default 4; Cisco `attack` defaults to 1 to avoid collateral DoS).
- SSL: certificate errors are ignored by default (self-signed/expired certs no longer fail);
  `-k/--insecure` remains supported for compatibility.
- Standalone scripts in each directory take precedence over these conventions.

## Verification Levels

| Level | Meaning |
|---|---|
| ✅ **L1 Live** | Verified against official/real-version images or real components, including command-execution markers and fixed-version retests |
| ✅ **Verified** | Exploitation validated in an isolated environment (see the subdirectory README for details) |
| 🔶 **Mock** | No real device; protocol-level / simulated-service validation |
| 🟡 **Record** | Public PoC / intelligence tracked, not reproduced in this repository |
| 🔧 **Framework** | Exploitation framework; endpoint not public |

## Vulnerability Index

| CVE / ID | Directory | Vulnerability | Verification | Batch |
|---|---|---|---|---|
| CVE-2026-14282 | [godam-wp](godam-wp-cve-2026-14282/README.md) | GoDAM WP <=1.12.2 `video/*` upload bypass → PHP shell | ✅ L1 live container (2.1.1 retest) | 08-14 |
| CVE-2026-16098 | [prosolution-wp](prosolution-wp-cve-2026-16098/README.md) | ProSolution WP Client <=2.0.10 unauth upload → PHP RCE | ✅ L1 live container (1.8.8 RCE / 2.0.11 retest) | 08-17 |
| CVE-2026-20349 | [cisco-asa-ftd](cisco-cve-2026-20349/README.md) | Cisco ASA/FTD SSL VPN DoS | 🔶 Mock (written authorization required) | 08-12 |
| CVE-2026-23744 | [mcpjam](mcpjam-cve-2026-23744/README.md) | MCPJam Inspector <=1.4.2 `/api/mcp/connect` unauth command injection RCE | ✅ Verified | 08-13 |
| CVE-2026-25938 | [fuxa](fuxa-cve-2026-25938/README.md) | FUXA 1.2.8~1.2.10 `/nodered/flows` unauth root RCE | ✅ L1 live container (1.2.11 retest) | 08-14 |
| CVE-2026-34486 | [tomcat](tomcat-cve-2026-34486/README.md) | Tomcat Tribes EncryptInterceptor bypass RCE | ✅ Verified (needs payload generation) | 08-12 |
| CVE-2026-39987 | [marimo](marimo-cve-2026-39987/README.md) | Marimo `/terminal/ws` unauth RCE | ✅ Verified | 08-12 |
| CVE-2026-48282 | [coldfusion](coldfusion-cve-2026-48282/README.md) | Adobe ColdFusion RDS (2025<=U9 / 2023<=U20) unauth arbitrary read/write → CFML webshell RCE | ✅ L1 live, 4 instances; **fixed versions still bypassable via absolute paths (incomplete patch)** | 08-17 |
| CVE-2026-49819 | [upsnap](upsnap-cve-2026-49819/README.md) | UpSnap 4.4.1~5.3.5 unauth initial superuser + `wake_cmd` → root RCE | ✅ L1 official image (5.4.0 retest) | 08-13 |
| CVE-2026-63030 + 60137 | [wp2shell](wp2shell-cve-2026-63030-60137/README.md) | WordPress 6.9.0-6.9.4 pre-auth RCE chain (nDay) | 🟡 Record (public tools) | 08-17 |
| CVE-2026-63077 | [teamcity](teamcity-cve-2026-63077/README.md) | TeamCity agent polling deserialization RCE | ✅ Verified | 08-12 |
| CVE-2026-64638 | [wordpress-xss2shell](wordpress-cve-2026-64638/README.md) | WordPress XSS → Shell full chain | ✅ Verified (XSS + RCE chain) | 08-12 |
| CVE-2026-66066 | [rails](rails-cve-2026-66066/README.md) | Rails <8.1.3.1 Active Storage / libvips pre-auth arbitrary file read → SKB → RCE | ✅ root RCE confirmed | 08-13 |
| CVE-2026-67195 | [perspective](perspective-cve-2026-67195/README.md) | Perspective 5.0.0 PolarsVirtualServer unauth eval injection RCE | ✅ Verified (self-written PoC) | 08-13 |
| CVE-2026-69098 | [kotaemon](kotaemon-cve-2026-69098/README.md) | kotaemon <=0.12.0 unauth deserialization RCE (0day, no patch) | ✅ Verified | 08-13 |
| CVE-2026-69263 | [flowise](flowise-cve-2026-69263/README.md) | Flowise 3.1.1 MCP denylist bypass (`npm_config_yes`) → unauth RCE | ✅ Verified | 08-13 |
| CVE-2026-71398 | [adobe-campaign](adobe-cve-2026-71398/README.md) | Adobe Campaign Classic unauth RCE | 🔧 Framework (endpoint not public) | 08-12 |
| CVE-2026-72776 | [agenticseek](agenticseek-cve-2026-72776/README.md) | AgenticSeek <=2.41.1 `/query` unauth → BashInterpreter RCE | ✅ L1 live container (mock LLM; fixed retest) | 08-14 |
| CVE-2026-72898 | [metabase](metabase-cve-2026-72898/README.md) | Metabase pre-auth SQLi → superuser / injection → RCE | ✅ Verified (incl. `exploit --cmd`) | 08-12 |
| CVE-2026-73034 | [dbgpt](dbgpt-cve-2026-73034/README.md) | DB-GPT <=0.8.1 `user-id` path traversal → root arbitrary file write (RCE prerequisite) | ✅ L1 real image | 08-13 |
| CVE-2026-73222 | [claude-code-studio](claude-code-studio-cve-2026-73222/README.md) | Claude Code Studio <1.29.4 `/api/execute` command injection | ✅ L1 live container (1.28.13 RCE / 1.29.4 fixed) | 08-14 |
| CVE-2026-73519 | [wolfstack](wolfstack-cve-2026-73519/README.md) | WolfStack <=25.9.1 hardcoded secret → unauth root RCE in containers | ✅ Verified | 08-13 |
| CVE-2026-15748 | [forminator-wp](forminator-wp-cve-2026-15748/README.md) | Forminator Forms <=1.56.1 unauth arbitrary file upload via forged Select/upload config → PHP RCE | ✅ L1 live container (1.56.1 RCE www-data / 1.56.2 retest) | 08-18 |
| CVE-2026-73665 | [freepbx-ucp](freepbx-ucp-cve-2026-73665/README.md) | FreePBX UCP <17.0.9 Socket.IO namespace bypass → AMI injection RCE | ✅ L1 live (real UCP 17.0.1 + real Asterisk 20.7 AMI) | 08-17 |
| CVE-2026-73678 | [mindsdb](mindsdb-cve-2026-73678/README.md) | MindsDB Minds Platform <=26.1.0 BYOK → scratchpad exec RCE | ✅ L1 live (cowork-server + mock LLM) | 08-17 |
| CVE-2026-73843 | [openchoreo](openchoreo-cve-2026-73843/README.md) | OpenChoreo <1.0.2 / 1.1.2 unauth `/api/proxy` + `/api/exec` (WS) → data-plane K8s operations / RCE | ✅ L1 live chain (v1.1.1 exec uid=0; v1.1.2 retest 404) | 08-17 |
| CVE-2026-8037 | [kemp](kemp-cve-2026-8037/README.md) | Kemp LoadMaster pre-auth RCE | 🔶 Mock (no real device) | 08-12 |
| CVE-2026-8452 | [citrix-netscaler](citrix-netscaler-cve-2026-8452/README.md) | Citrix NetScaler SAML heap overflow pre-auth root RCE | 🟡 Record (watchTowr PoC public, environment too heavy) | 08-17 |
| CVE-2024-45519 | [zimbra-postjournal](zimbra-postjournal-cve-2024-45519/README.md) | Zimbra PostJournal SMTP `RCPT TO` `$()` injection -> unauth RCE (official patch incomplete; also CVE-2025-71275) | 🔶 Mock-validated SMTP PoC | 08-18 |
| CVE-2026-42271 + 48710 | [litellm](litellm-cve-2026-42271/README.md) | LiteLLM MCP stdio test endpoint command spawn + Starlette BadHost auth bypass -> unauth RCE (CVSS 10, KEV) | ✅ L1 live container (1.83.5 RCE root / 1.83.6 retest 403+422) | 08-18 |
| CVE-2026-46339 | [9router](9router-cve-2026-46339/README.md) | 9router <=0.4.36 unprotected `/api/cli-tools/*` + `/api/mcp/*` -> custom plugin spawn RCE | ✅ L1 live source (0.4.36 RCE / 0.4.46 retest 403+401) | 08-18 |
| CVE-2026-9586 | [switchvox](switchvox-cve-2026-9586/README.md) | Switchvox SMB `/pa` PolycomIPPhone `PhoneIP` unauth SQLi -> `COPY TO PROGRAM` RCE | 🔶 Mock-validated time-based probe | 08-18 |
| CVE-2026-9198 | [langflow](langflow-cve-2026-9198/README.md) | Langflow unauth RCE | ✅ Verified | 08-12 |
| CVE-2026-52608 | [reportico](reportico-cve-2026-52608/README.md) | reportico-web <=8.1.0 PreExecuteCode unauth PHP code injection -> RCE (SAFE-mode bypass) | ✅ L1 live container (www-data RCE, safe_design_mode bypass) | 08-19 |
| GHSA-p9r8-2q67-fp86 | [ait-gui](ait-gui-ghsa-p9r8-2q67-fp86/README.md) | AIT-GUI <=2.5.1 unauth command execution / CSRF / `/seq` traversal (0.0.0.0 bind) | ✅ L1 live (2.5.1 RCE-chain / 2.5.2 retest) | 08-20 |
| CVE-2026-19478 | [gitlab](gitlab-cve-2026-19478/README.md) | GitLab CE/EE GraphQL `@gl_introduced` fallback-field unauth code injection (data deletion/modification) | 🟡 Record (safe public_send(touch) probe) | 08-20 |
| 0day (no CVE) | [geoserver-jsonarraycontains](geoserver-jsonarraycontains-0day/README.md) | GeoServer jsonArrayContains SQLi → `COPY TO PROGRAM` RCE | ✅ L1 live container (0day) | 08-14 |
| - | [vicon-viconnet](vicon-viconnet-rce/README.md) | Vicon ViconNet Gateway pre-auth SYSTEM RCE | 🔶 Mock (no real device) | 08-12 |

## Repository Layout

```text
exploit/
├── README.md                      # This file: index, conventions, compliance
├── <cve>-<product>-cve-<id>/      # One directory per vulnerability
│   ├── README.md                  # Details, reproduction steps, fixed-version retest
│   ├── exp.py / poc.js / *.sh     # Self-written or curated exploit scripts
│   └── mock_*.py / lab_*.py       # Local simulators for dependent services (isolated validation)
└── .gitignore
```

## Changelog

| Batch | Description |
|---|---|
| 2026-08-12 | Initial batch: Metabase / Langflow / Marimo / Tomcat / WordPress / TeamCity / Vicon / Kemp / Cisco / Adobe Campaign |
| 2026-08-13 | Weekly additions: MCPJam / Flowise / WolfStack / Rails / DB-GPT / kotaemon / Perspective / UpSnap |
| 2026-08-14 | Weekly additions: AgenticSeek / Claude Code Studio / FUXA / GoDAM WP / GeoServer 0day |
| 2026-08-17 | Weekly additions: ColdFusion RDS (incl. incomplete-patch finding) / ProSolution WP / MindsDB / FreePBX UCP (L1) / OpenChoreo (exec chain) / Citrix NetScaler / wp2shell |
| 2026-08-18 | Weekly additions: Forminator Forms CVE-2026-15748 unauth PHP upload RCE (L1, incl. REST-media webshell discovery and 1.56.2 retest) |
| 2026-08-18 | FOFA TOP10 batch: LiteLLM CVE-2026-42271+48710 (L1, BadHost variant) / 9router CVE-2026-46339 (L1, SSE output echo) / Switchvox CVE-2026-9586 (mock time-based SQLi probe) / Zimbra PostJournal CVE-2024-45519 (mock SMTP PoC) |
| 2026-08-20 | Weekly additions: AIT-GUI GHSA-p9r8-2q67-fp86 unauth command execution / CSRF / `/seq` traversal (L1, 2.5.1 vs 2.5.2) · GitLab CVE-2026-19478 (record, safe check) |
| 2026-08-19 | Weekly additions: Reportico CVE-2026-52608 PreExecuteCode unauth PHP injection RCE (L1, www-data + SAFE-mode bypass) |

## References & Compliance

- Each subdirectory README contains root-cause analysis, reproduction steps, fixed versions, and public
  reference links.
- Intelligence and verification data come from public sources: NVD, CISA KEV, vendor security advisories
  (Adobe / Microsoft / JetBrains, etc.), watchTowr Labs, Wordfence, GHSA, and more, cross-checked across
  multiple sources.
- This project is for **defensive research** only: helping blue teams / security researchers confirm
  exposure, validate patch effectiveness, and write detection rules.
- Do not use against unauthorized targets; any misuse is solely the responsibility of the user.

---

**License / Disclaimer**: this repository is provided without any express or implied warranty.
By using it you confirm that you have legal authorization to test the target systems.
