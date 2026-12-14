root@LAPTOP-06IQGNN3:~/security/evm-security-lab# cat > docs/test-reports/echidna.md <<'EOF'
root@LAPTOP-06IQGNN3:~/security/evm-security-lab# cat > docs/test-reports/echidna.md <<'EOF'
# Echidna Property-Based Testing Report
## Environment
## Environment
| Item | Value |
| Item | Value |
|---|---|rk | Echidna |
| Framework | Echidna |.0 |
| Echidna version | 2.4.0 |9 |
| Solidity compiler | 0.8.39 | | 0.8.39 |
| Foundry project compiler pin | 0.8.39 |
| Test mode | property |Enabled; succeeded in all three campaigns |
| Slither integration | Enabled; succeeded in all three campaigns |
## Harnesses and campaign results
## Harnesses and campaign results
### 1. SecureVaultHarness
### 1. SecureVaultHarness
File: `test/echidna/SecureVaultHarness.sol`
File: `test/echidna/SecureVaultHarness.sol`
Tests ordinary multi-user deposits and withdrawals using two actor
Tests ordinary multi-user deposits and withdrawals using two actor
contracts.
Properties:
Properties:
- `echidna_vault_is_solvent`
- `echidna_vault_is_solvent`atches_ghost`
- `echidna_user_accounting_matches_ghost`
Command:
Command:
```bash
```bash test/echidna/SecureVaultHarness.sol \
echidna test/echidna/SecureVaultHarness.sol \
  --contract SecureVaultHarness \
  --test-mode property \
  --test-limit 5000 \
  --seq-len 30
>
> ^C
root@LAPTOP-06IQGNN3:~/security/evm-security-lab# echidna test/echidna/VulnerableVaultHarness.sol \
  --contract VulnerableVaultHarness \
  --test-mode property \
  --test-limit 20000 \
  --seq-len 30
[2026-12-14 16:47:55.43] Compiling `test/echidna/VulnerableVaultHarness.sol`... Done! (0.345827056s)
Analyzing contract: /root/security/evm-security-lab/test/echidna/VulnerableVaultHarness.sol:VulnerableVaultHarness
[2026-12-14 16:47:55.79] Running slither on `test/echidna/VulnerableVaultHarness.sol`... Done! (0.361887999s)
echidna_victim_accounting_matches_ghost: passing
echidna_vault_is_solvent: failed!💥
  Reason: ReturnFalse
  Call sequence:
    VulnerableVaultHarness.depositAttacker() Value: 0x1
    VulnerableVaultHarness.depositVictim() Value: 0x1
    VulnerableVaultHarness.attack()

Traces:

echidna_attacker_accounting_matches_ghost: passing

Unique instructions: 2891
Unique codehashes: 4
Corpus size: 15
Seed: 6507143376346956723
Total calls: 20040

root@LAPTOP-06IQGNN3:~/security/evm-security-lab# echidna test/echidna/VulnerableVaultHarness.sol \
  --contract VulnerableVaultHarness \
  --test-mode property \
  --test-limit 20000 \
  --seq-len 30
[2026-12-14 16:48:29.44] Compiling `test/echidna/VulnerableVaultHarness.sol`... Done! (0.364826583s)
Analyzing contract: /root/security/evm-security-lab/test/echidna/VulnerableVaultHarness.sol:VulnerableVaultHarness
[2026-12-14 16:48:29.81] Running slither on `test/echidna/VulnerableVaultHarness.sol`... Done! (0.396679014s)
echidna_victim_accounting_matches_ghost: passing
echidna_vault_is_solvent: failed!💥
  Reason: ReturnFalse
  Call sequence:
    VulnerableVaultHarness.depositAttacker() Value: 0x1
    VulnerableVaultHarness.depositVictim() Value: 0x1
    VulnerableVaultHarness.attack()

Traces:

echidna_attacker_accounting_matches_ghost: passing

Unique instructions: 2784
Unique codehashes: 4
Corpus size: 10
Seed: 775930750014036437
Total calls: 20040

root@LAPTOP-06IQGNN3:~/security/evm-security-lab#
Then stage the corrected report and inspect the final state:

```bash
git add docs/test-reports/echidna.md

git diff --cached --check
git diff --cached --stat
git status
git diff --cached -- docs/test-reports/echidna.md
Command 'Then' not found, did you mean:
  command 'when' from deb when (1.1.45-1)
Try: apt install <deb name>
> ^C
root@LAPTOP-06IQGNN3:~/security/evm-security-lab# git add docs/test-reports/echidna.md

git diff --cached --check
git diff --cached --stat
git status
git diff --cached -- docs/test-reports/echidna.md
 .gitignore                                    |   3 +
 docs/test-reports/echidna.md                  |  35 +++++++++++
 docs/threat-models/echidna-reentrancy.md      |  98 +++++++++++++++++++++++++++++
 test/echidna/SecureVaultHarness.sol           |  78 +++++++++++++++++++++++
 test/echidna/SecureVaultReentrancyHarness.sol | 128 ++++++++++++++++++++++++++++++++++++++
 test/echidna/VulnerableVaultHarness.sol       | 133 ++++++++++++++++++++++++++++++++++++++++
 6 files changed, 475 insertions(+)
On branch tooling/echidna
Your branch is up to date with 'origin/tooling/echidna'.

Changes to be committed:
  (use "git restore --staged <file>..." to unstage)
        modified:   .gitignore
        new file:   docs/test-reports/echidna.md
        new file:   docs/threat-models/echidna-reentrancy.md
        new file:   test/echidna/SecureVaultHarness.sol
        new file:   test/echidna/SecureVaultReentrancyHarness.sol
        new file:   test/echidna/VulnerableVaultHarness.sol

diff --git a/docs/test-reports/echidna.md b/docs/test-reports/echidna.md
new file mode 100644
index 0000000..c804527
--- /dev/null
+++ b/docs/test-reports/echidna.md
@@ -0,0 +1,35 @@
+# Echidna Property-Based Testing Report
+
+## Environment
+
+| Item | Value |
+|---|---|
+| Framework | Echidna |
+| Echidna version | 2.4.0 |
+| Solidity compiler | 0.8.39 |
+| Foundry project compiler pin | 0.8.39 |
+| Test mode | property |
+| Slither integration | Enabled; succeeded in all three campaigns |
+
+## Harnesses
+
+### 1. SecureVaultHarness
+
+File: `test/echidna/SecureVaultHarness.sol`
+
+Tests ordinary multi-user deposits and withdrawals using two actor
+contracts.
+
+Properties:
+
+- `echidna_vault_is_solvent`
+- `echidna_user_accounting_matches_ghost`
+
+Configuration:
+
+```bash
+echidna test/echidna/SecureVaultHarness.sol \
+  --contract SecureVaultHarness \
+  --test-mode property \
+  --test-limit 5000 \
+  --seq-len 30
\ No newline at end of file