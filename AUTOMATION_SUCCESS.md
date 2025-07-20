# 자동화 시스템 구현 완료

## 구현된 기능

### 1. BackgroundScheduler
- Redis/Sidekiq 없이 Rails 내장 Thread로 구현
- 서버 시작 시 자동 실행
- 1분마다 다음 작업 수행:
  - 활성 캠페인 구글 시트 동기화
  - 미검증 신청자 SNS 검증
  - 3일 지난 신청자 메일 발송

### 2. 자동 동기화
- 캠페인이 활성화되면 매분 구글 시트 확인
- 새로운 신청자 자동 추가
- 기존 신청자 정보 업데이트
- 선정/탈락 상태 동기화

### 3. 자동 SNS 검증
- 신청자가 추가되면 즉시 검증 시작
- 네이버 블로그, 인스타그램, 스레드 확인
- 검증 결과에 따라 선정/탈락 자동 결정

### 4. 자동 메일 발송
- 신청일로부터 3일 후 자동 발송
- 선정자: 선정 메일
- 탈락자: 탈락 메일
- Gmail SMTP 사용

## 확인 방법

### 로그 확인
```bash
tail -f log/development.log | grep -E "(BackgroundScheduler|Syncing|Verifying|Sending)"
```

### Rails Console에서 확인
```ruby
# 스케줄러 상태 확인
BackgroundScheduler.instance.running?

# 수동 실행
BackgroundScheduler.instance.send(:run_scheduled_tasks)
```

## 설정 필요 사항

### Gmail 메일 발송
1. `.env` 파일 생성
2. Gmail 앱 비밀번호 설정
```
SMTP_USER_NAME=your-email@gmail.com
SMTP_PASSWORD=your-app-password
```

## 작동 확인됨
- ✅ 서버 시작 시 자동 실행
- ✅ 1분마다 구글 시트 동기화
- ✅ 새 신청자 자동 검증
- ✅ 3일 후 메일 발송 스케줄링