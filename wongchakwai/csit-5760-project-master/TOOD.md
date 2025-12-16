# Project TODO

This file lists the actionable tasks for finishing the project report and the programming work (contracts, tests, frontend, CI, deployment).

## Report Tasks

- [ ] Fill report metadata
  - Populate `report.tex` title page with project title, author name, student ID, instructor, and semester.
- [ ] Replace placeholder content
  - Update overview, objectives, background and motivation with the actual project description and goals.
- [ ] Add system architecture diagram
  - Create or add `architecture.png` showing deployment and component interactions (frontend, smart contracts, network nodes, off-chain services).
- [ ] Update technology stack
  - List exact tools and versions used: Solidity compiler version, Hardhat/Foundry, Node, React/Vite, libraries, and testnets.
- [ ] Replace example contract snippet
  - Insert representative excerpts from `packages/network/contracts` (e.g., `Sensor.sol`, `Network.sol`, `Counter.sol`) and document function roles.
- [ ] Document interface and function table
  - Produce a table listing real contract functions, visibility, and short descriptions.
- [ ] Add test cases and logs
  - Add automated test descriptions and paste sample test code/logs from `packages/network/test` or artifacts. Include expected/actual results.
- [ ] Run security checks and document audit
  - Run static analysis (Slither/MythX or similar) and manual checks; summarize findings and mitigations in the Security Audit chapter.
- [ ] Appendices: deployment & artifacts
  - Include deployment scripts, `packages/network/artifacts` outputs, and commands used for deployment/verification as appendices.
- [ ] LaTeX compile and fix issues
  - Compile `report.tex` to PDF, resolve missing images/LaTeX errors, and ensure figures/tables render correctly.
- [ ] Proofread and finalize report
  - Run final review for clarity, consistency, formatting, update the table of contents, and produce final PDF.

## Programming / Implementation Tasks

- [ ] Verify smart contracts
  - Compile and run tests for contracts in `packages/network` using Hardhat/Foundry; fix failing tests and update artifacts.
- [ ] Add or update deployment scripts
  - Create/verify scripts for deploying contracts (files in `packages/network/scripts`), include example CLI commands and network configs.
- [ ] Frontend integration
  - Ensure `apps/frontend` connects to contract ABIs and deployed addresses; update `react-router.config.ts`, `app/routes`, and demo flows.
- [ ] Dashboard for monitoring/analytics
  - Implement dashboard UI that queries contract state and displays metrics; support direct on-chain queries from client or a light backend.
- [ ] Run linters & type checks
  - Run `pnpm`/`npm` scripts to run TypeScript checks, ESLint, and Solidity compile checks; fix issues or add documented exceptions.
- [ ] Add automated CI tasks
  - Add GitHub Actions workflows to run linters, typechecks, contract tests, and build `report.tex` into a PDF artifact.
- [ ] Containerization & demo
  - Verify or create `Dockerfile` for `apps/frontend` and add instructions to run a demo locally (optionally `docker-compose`).
- [ ] Documentation & README updates
  - Update `README.md` files (root, `apps/frontend`, `packages/network`) with build, test, deploy, and run instructions.

## Optional / Nice-to-have

- [ ] Automated security scanning in CI
  - Integrate Slither or other security tools into CI to run on PRs.
- [ ] End-to-end demo script
  - Provide a scripted demo that deploys contracts to a testnet or local node and runs a short UI flow showcasing features.
