# Contributing to Huis Clos

> Welcome to Huis Clos! This document provides guidelines for contributing to the project.

## Table of Contents

1. [Getting Started](#getting-started)
2. [Development Workflow](#development-workflow)
3. [Coding Standards](#coding-standards)
4. [Git Conventions](#git-conventions)
5. [Testing](#testing)
6. [Documentation](#documentation)
7. [Security](#security)

---

## Getting Started

### Prerequisites

- [mise](https://mise.jdx.dev/) (pins Node.js, pnpm and every CI tool in `mise.toml`)
- Git, with SSH commit signing for the gate attestation, and `ssh-keygen`
- [`gh`](https://cli.github.com/), logged in (`just check` reads the pull request title)
- `sonar-scanner` and a `SONAR_TOKEN` for the self-hosted SonarQube (`just gate` only)

### Setting Up Development Environment

```bash
# Clone the repository
git clone https://github.com/benoit-bremaud/huis-clos.git
cd huis-clos

# Toolchain, dependencies and git hooks (lefthook)
mise install
mise x -- just setup
```

### Running the Project

```bash
# Development (mobile + backend)
pnpm dev

# Mobile only
pnpm dev:mobile

# Backend only
pnpm dev:backend

# Run tests with coverage (skips the packages listed in no_tests_yet)
mise x -- just test

# Lint
pnpm lint

# Build
pnpm build
```

---

## Development Workflow

### 1. Issue First Approach

**NO development can start without an associated GitHub issue.**

1. Browse or create a GitHub issue
2. Get the issue ID (e.g., `#42`)
3. Create a feature branch following naming conventions
4. Develop and commit following conventions
5. Push and create a Pull Request
6. Pass the local CI: `just check` on every push, then `mise x -- just gate` on the pushed head
7. Merge via Squash with `mise x -- just merge <pr>` (refused without the gate attestation)
8. Delete the temporary branch

### 2. Creating an Issue

Use the GitHub issue templates provided in `.github/ISSUE_TEMPLATE/`.

Required information:
- Clear description of the problem or feature
- Type (Bug, Feature, Improvement, Task)
- Priority level
- Scope affected
- Definition of Done checklist

### 3. Submitting a Pull Request

Use the PR template in `.github/PULL_REQUEST_TEMPLATE.md`.

Required information:
- Related issue (Closes #XX)
- Type of change
- Description of changes
- Files changed
- Checklist completion

---

## Coding Standards

### Language

| Content Type | Language |
|--------------|----------|
| Source code | **English only** |
| Commit messages | **English only** (Conventional Commits) |
| PR titles & descriptions | **English only** |
| Technical documentation | **English only** |
| Code comments | **English only** |
| Variable/function/class names | **English only** |
| i18n translation keys | **English only** (e.g., `auth.login.title`) |
| i18n FR values | French |
| i18n EN values | English |

### i18n Rule (Critical)

**FORBIDDEN**: Hardcoded text in React Native components.
**REQUIRED**: Use translation keys with the i18n library.

```typescript
// ✅ CORRECT
<Text>{t('auth.login.welcome')}</Text>

// ❌ INCORRECT
<Text>Bienvenue sur Huis Clos</Text>
```

### TypeScript

```typescript
// Strict mode enabled
// Named exports only
// Order of imports: React → Libraries → Relative → Absolute

import React from 'react';
import { useDispatch, useSelector } from 'react-redux';
import { externalLib } from 'external-lib';
import { User } from '@huis-clos/shared/types';
import { authActions } from './auth.actions';

// Interfaces for extensible shapes
interface UserProfile {
  id: string;
  name: string;
  // ...
}

// Types for unions/primitives
type AuthStatus = 'idle' | 'loading' | 'authenticated' | 'error';
```

### React Native

- Use hooks for everything (no class components)
- Use StyleSheet for styling
- Functional components with TypeScript
- React Navigation for routing

### NestJS

- Feature modules with clean architecture
- Services for business logic
- Controllers for HTTP handlers
- DTOs with class-validator
- TypeORM/Prisma for database models

---

## Git Conventions

### Branch Naming

```
type/issueId-kebab-description
```

**Allowed types:**
- `feat/` - New feature
- `fix/` - Bug fix
- `docs/` - Documentation only
- `refactor/` - Code refactoring
- `test/` - Test additions/modifications
- `build/` - Build configuration
- `chore/` - Maintenance tasks
- `perf/` - Performance optimization
- `ci/` - Local CI and tooling

**Examples:**
```
feat/42-add-jwt-refresh-flow
fix/108-fix-login-crash-on-ios
docs/15-update-api-documentation
```

### Commit Messages (Conventional Commits)

```
type(scope): subject
type(scope)!: subject      # breaking change, with a BREAKING CHANGE: footer
```

**Allowed types:** `feat|fix|docs|chore|refactor|test|ci|build|perf`

**Scope:** optional and open (lowercase, e.g. `crypto`, `relay`, `mobile`, `backend`, `shared`).

One script checks the format everywhere: `scripts/check-commit-msg.sh` (commit-msg hook, every
commit of the branch and the pull request title in `just check`).

**Examples:**
```
feat(auth): add jwt refresh token mechanism
fix(profile): resolve avatar upload timeout error
docs(contributing): add branching policy documentation
```

**Subject:** imperative, no final period, aim for 72 characters, 100 at most.

### Pull Request Title

Same format as commits: `type(scope): subject`

### Merge Strategy

**Squash only** is mandatory.

After squash merge:
- Delete the source branch automatically
- Keep the conventional commit message

---

## Testing

### Requirements Before Merge

| Test Type | Status | Blocking |
|-----------|--------|----------|
| Unit Tests | Required | **BLOCKING** |
| Lint (ESLint) | Required | **BLOCKING** |
| TypeScript Build | Required | **BLOCKING** |
| Coverage | Minimum 80% (Jest `coverageThreshold`, all sources) | **BLOCKING** |

### Running Tests

```bash
# All tested packages, with coverage and the 80 % floor
mise x -- just test

# One package, watch mode
pnpm --filter huis-clos-backend run test:watch
```

### Local CI

No GitHub Actions: every check runs on your machine (`justfile`, `lefthook.yml`).

| Tier | Command | When | Runs |
|------|---------|------|------|
| L0 | `just fast` | pre-commit hook | gitleaks, ESLint and typos on the staged files |
| L1 | `just check` | pre-push hook | frozen-lockfile install, wiring tests, lint, typos, typecheck, tests with coverage, build, Semgrep CE, osv-scanner, gitleaks on the full history, branch / commit / PR title conventions |
| L2 | `mise x -- just gate` | before every merge, on the pushed head | `just check` + SonarQube quality gate on the clean HEAD, then the signed attestation on the head SHA |

- A package with no test suite yet is listed in `no_tests_yet` (justfile) with its issue; the gate
  prints it on every run and fails once that package gains a test, so the entry must go.
- A dependency advisory is fixed by upgrading the direct dependency; a `pnpm.overrides` entry in the
  root `package.json` only when no direct bump fixes it. One that nothing fixes yet is waived in
  `osv-scanner.toml` with its path, the reason and an expiry; any new one fails `just check`. A
  waiver is per advisory: it also hides that advisory on any other path, so re-check it whenever
  the dependency tree changes.
- `just gate` has no doc-coverage counter (#68) nor E2E/smoke suite (#67) yet: it prints a
  `WARNING … not run` line for each, so every merge asks the owner until both land.

### Writing Tests

- Write unit tests for all new functions/components
- Use Jest for unit tests
- Aim for meaningful tests, not just coverage

---

## Documentation

### Required Documentation

- `README.md`: Installation, startup, architecture
- `docs/`: Detailed technical documentation
- `API.md`: REST API documentation
- JSDoc comments for public functions
- README for complex modules/components

### Documentation Structure

```
docs/
├── architecture/
│   ├── overview.md
│   ├── frontend.md
│   └── backend.md
├── api/
│   ├── authentication.md
│   └── endpoints.md
├── i18n/
│   └── translation-guide.md
└── contributing.md
```

---

## Security

### Non-Negotiable Rules

- **NO** API keys, passwords, or secrets in code
- **NO** sensitive information in logs
- **ALL** sensitive variables in `.env` (not tracked by Git)
- **ALL** API keys in `.env.example` with example values
- **Authentication**: the identity key signs a single-use, short-lived nonce bound to the TLS connection (`tls-exporter`, ADR-0004; see `docs/mvp-scope.md`, Phase 1)
- **TLS**: TLS 1.3 only, terminated in the backend (see `docs/mvp-scope.md` § Transport security)
- **CORS**: Restrictive configuration

### Input Validation

- **Backend**: Systematic DTO validation
- **Mobile**: Form validation on client + server
- **Sanitization**: XSS and SQL injection protection

---

## Resources

- [AGENT.md](./AGENT.md) - AI Assistant Guidelines
- [README.md](./README.md) - Project overview
- [docs/mvp-scope.md](./docs/mvp-scope.md) - MVP scope
- [Conventional Commits](https://www.conventionalcommits.org/)
- [React Native Docs](https://reactnative.dev/)
- [NestJS Docs](https://docs.nestjs.com/)

---

## Architecture Checklist

**Critical**: All code must follow Clean Architecture principles. See [docs/architecture/clean-solid.md](./docs/architecture/clean-solid.md).

### Layer Compliance

#### Domain Layer (inner circle)
- [ ] Contains pure business logic only
- [ ] No framework imports (NestJS, Express, React, etc.)
- [ ] No infrastructure code (DB, HTTP, file system)
- [ ] Defines interfaces/ports only

#### Application Layer (use cases)
- [ ] Orchestrates domain logic
- [ ] Depends only on domain layer
- [ ] Contains use case classes/functions
- [ ] No presentation or infrastructure concerns

#### Infrastructure Layer (outer circle)
- [ ] Implements interfaces from domain/application
- [ ] Contains framework code
- [ ] Handles persistence, HTTP, external services

#### Presentation Layer (outer circle)
- [ ] Handles user input/output
- [ ] Calls application layer
- [ ] No business logic

### Dependency Rule
- [ ] No imports from infrastructure to inner layers
- [ ] No imports from presentation to inner layers
- [ ] Imports flow inward only
- [ ] Dependencies injected via constructor

### SOLID Principles
- [ ] **Single Responsibility**: Each class has one reason to change
- [ ] **Open/Closed**: Open for extension, closed for modification
- [ ] **Interface Segregation**: Small, focused interfaces
- [ ] **Dependency Inversion**: Depend on abstractions, not concretions

## Questions?

If you have questions, please open an issue for discussion.

---

**Document maintainer:** Benoit Bremaud
**Last updated:** 2025-02-11
**Version:** 1.0.0
