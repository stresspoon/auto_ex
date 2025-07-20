# 자동화 시스템 설정 가이드

## 문제: 자동 검증과 동기화가 작동하지 않음

### 원인
1. Redis가 설치/실행되지 않음
2. Sidekiq이 실행되지 않음
3. Whenever(cron) 작업이 활성화되지 않음

## 해결 방법

### 1. Redis 설치 및 실행
```bash
# Redis 설치
brew install redis

# Redis 시작
brew services start redis

# 또는 수동으로 실행
redis-server
```

### 2. Sidekiq 실행
새 터미널에서:
```bash
bundle exec sidekiq
```

### 3. Cron 작업 활성화
```bash
# crontab 업데이트
bundle exec whenever --update-crontab

# 확인
crontab -l
```

### 4. 프로세스 관리 (Foreman 사용)
Procfile이 이미 있으므로:
```bash
# 모든 프로세스 한번에 시작
bundle exec foreman start
```

## Gmail SMTP 설정

### 1. Gmail 계정 설정
1. Gmail 계정에서 2단계 인증 활성화
2. 앱 비밀번호 생성:
   - Google 계정 설정 → 보안 → 2단계 인증 → 앱 비밀번호
   - "메일" 선택하고 비밀번호 생성

### 2. 환경 변수 설정
`.env` 파일 생성:
```
SMTP_USER_NAME=your-email@gmail.com
SMTP_PASSWORD=your-app-password-here
DEFAULT_FROM_EMAIL=your-email@gmail.com
```

## 테스트 방법

### 1. 수동으로 동기화 실행
```ruby
rails console
GoogleSheetSyncJob.perform_now(campaign_id)
```

### 2. 수동으로 검증 실행
```ruby
rails console
applicant = Applicant.find_by(verified: false)
VerifySnsJob.perform_now(applicant.id)
```

## 현재 상태
- 구글 시트 동기화: 수동으로만 작동
- SNS 검증: 구현되었으나 자동 실행 안됨
- 메일 발송: Gmail SMTP 설정 필요

## 임시 해결책 (Redis 없이)
Rails Console에서 수동 실행:
```ruby
# 1분마다 실행하고 싶은 경우
loop do
  Campaign.active.each do |campaign|
    GoogleSheetSyncJob.new.perform(campaign.id)
  end
  sleep 60
end
```