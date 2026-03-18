---
name: merge-worktree
description: Git worktree 브랜치를 타겟 브랜치에 스쿼시 머지하고 구조화된 커밋 메시지를 생성합니다
user_invocable: true
---

# merge-worktree

현재 worktree 브랜치의 모든 변경사항을 타겟 브랜치에 스쿼시 머지합니다.
커밋 메시지 품질을 최우선으로 합니다.

## Workflow

### Phase 1: 검증 (Validation)

1. 현재 디렉토리가 git worktree인지 확인합니다.
   - worktree가 아니면 안내 메시지와 함께 종료합니다.
2. 현재 브랜치명을 확인합니다.
3. 타겟 브랜치를 결정합니다 (기본: `main`).
4. Working tree가 깨끗한지 확인합니다.
   - 커밋되지 않은 변경이 있으면 먼저 처리할지 사용자에게 확인합니다.

### Phase 2: 변경사항 분석 (Research)

**이 단계가 가장 중요합니다. 충분한 시간을 들여 변경사항을 완전히 이해하세요.**

1. 커밋 히스토리를 조회합니다:
   ```
   git log --oneline target..HEAD
   ```
2. 전체 diff를 확인합니다:
   ```
   git diff target...HEAD --stat
   ```
3. 변경량이 큰 파일을 중점적으로 분석합니다.
4. 변경의 목적과 맥락을 파악합니다.

### Phase 3: 타겟 브랜치 준비 (Target Preparation)

1. 원본 저장소에서 타겟 브랜치 상태를 확인합니다.
2. WIP 커밋이 있으면 사용자에게 경고합니다.
3. 리모트가 있으면 최신 버전을 fetch합니다.

### Phase 4: 스쿼시 머지 (Squash Merge)

1. 원본 저장소의 타겟 브랜치에서 스쿼시 머지를 실행합니다.
2. **충돌이 발생하면 즉시 중단**하고 사용자에게 수동 해결을 안내합니다.
   - 절대로 충돌을 자동 해결하지 않습니다.

### Phase 5: 커밋 메시지 작성 (Commit Message)

Phase 2에서 분석한 내용을 바탕으로 구조화된 메시지를 작성합니다:

```
type(scope): 간결한 요약 (72자 이내)

변경 목적과 맥락을 설명하는 단락.

Changes:
- category: 변경 내용 설명
- category: 변경 내용 설명

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
```

- **type**: feat, fix, refactor, docs, style, test, chore
- **scope**: 변경 영역 (예: feed, auth, scoring)
- 요약은 72자 이내로 작성합니다.

### Phase 6: 확인 (Verification)

1. 커밋이 성공적으로 생성되었는지 확인합니다.
2. 사용자에게 안내합니다:
   - Worktree 정리 방법: `git worktree remove <path>`
   - 푸시 방법: `git push origin <branch>`

## 핵심 원칙

- **커밋 메시지 품질이 최우선입니다** — Phase 2에서 충분히 분석하세요.
- **충돌은 절대 자동 해결하지 않습니다.**
- **파괴적 작업은 반드시 사용자 확인을 받습니다.**
- **Pre-commit 훅을 항상 존중합니다.**
