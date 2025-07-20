# 📱 Instagram & Threads API 설정 가이드

## 🔑 API 키 획득 방법

### 📸 Instagram Basic Display API

#### 1단계: Facebook Developer 계정 생성
```
1. https://developers.facebook.com/ 접속
2. "시작하기" 버튼 클릭
3. Facebook 계정으로 로그인 (없으면 새로 생성)
4. 전화번호 인증 완료
5. 개발자 약관 동의
```

#### 2단계: 새 앱 생성
```
1. 우상단 "내 앱" 클릭
2. "앱 만들기" 선택
3. 앱 유형: "소비자" 또는 "기타" 선택
4. 앱 정보 입력:
   - 앱 이름: "experiencer-selector" (또는 원하는 이름)
   - 앱 연락처 이메일: 본인 이메일
   - 앱 목적: "앱에서 Instagram 콘텐츠 표시"
```

#### 3단계: Instagram Basic Display 제품 추가
```
1. 앱 대시보드에서 "제품" 탭 클릭
2. "Instagram Basic Display" 찾아서 "설정" 클릭
3. "만들기" 버튼 클릭
```

#### 4단계: Instagram 앱 설정
```
1. Instagram Basic Display > 기본 설정으로 이동
2. 다음 정보 입력:
   - 유효한 OAuth 리디렉션 URI: 
     * https://yourdomain.com/auth/instagram/callback
     * http://localhost:3000/auth/instagram/callback (개발용)
   - 인증 해제 URL:
     * https://yourdomain.com/auth/instagram/deauth
     * http://localhost:3000/auth/instagram/deauth (개발용)
   - 데이터 삭제 요청 URL:
     * https://yourdomain.com/auth/instagram/deletion
     * http://localhost:3000/auth/instagram/deletion (개발용)
3. "변경 내용 저장" 클릭
```

#### 5단계: Instagram 테스터 추가
```
1. Instagram Basic Display > 역할 > 역할로 이동
2. "Instagram 테스터 추가" 클릭
3. 본인의 Instagram 사용자명 입력
4. Instagram 앱에서 초대 수락:
   - Instagram 앱 → 설정 → 개인정보 및 보안 → 앱 및 웹사이트
   - "테스터 초대" 수락
```

#### 6단계: 액세스 토큰 생성
```
1. Instagram Basic Display > 기본 설정으로 이동
2. "사용자 토큰 생성" 섹션에서 "토큰 생성" 클릭
3. Instagram 로그인 및 권한 승인
4. 생성된 액세스 토큰 복사 (이것이 INSTAGRAM_ACCESS_TOKEN)
```

#### 7단계: 앱 ID와 시크릿 확인
```
1. 앱 설정 > 기본 설정으로 이동
2. 다음 정보 확인:
   - 앱 ID (이것이 INSTAGRAM_APP_ID)
   - 앱 시크릿 (이것이 INSTAGRAM_APP_SECRET)
```

### 🧵 Threads API

**Threads API는 Instagram과 동일한 앱을 사용합니다!**

```
Threads API는 현재 Instagram Basic Display API와 통합되어 있습니다.
위에서 설정한 Instagram 앱의 동일한 자격 증명을 사용하여 Threads 데이터에 액세스할 수 있습니다.

별도의 설정이 필요하지 않으며, Instagram 액세스 토큰으로 Threads API도 호출 가능합니다.
```

## 🔧 환경 변수 설정

### .env 파일에 추가
```bash
# Instagram API Settings
INSTAGRAM_APP_ID=123456789012345
INSTAGRAM_APP_SECRET=abcdef1234567890abcdef1234567890
INSTAGRAM_ACCESS_TOKEN=IGQVJ...매우긴토큰...

# Threads API Settings (Instagram과 동일한 값 사용)
THREADS_APP_ID=123456789012345
THREADS_APP_SECRET=abcdef1234567890abcdef1234567890
THREADS_ACCESS_TOKEN=IGQVJ...매우긴토큰...
```

## 🧪 API 테스트

### 1. Instagram API 테스트
```ruby
# Rails 콘솔에서 실행
instagram_api = InstagramApiService.new
response = instagram_api.get_user_info("test_username")
puts response.inspect
```

### 2. Threads API 테스트
```ruby
# Rails 콘솔에서 실행
threads_api = ThreadsApiService.new
response = threads_api.get_user_info("test_username")
puts response.inspect
```

## ⚠️ 중요 사항

### API 제한사항
```
1. Instagram Basic Display API:
   - 시간당 200회 호출 제한
   - 액세스 토큰은 60일간 유효
   - 새로고침 토큰으로 갱신 필요

2. Threads API:
   - Instagram API와 동일한 제한사항 적용
   - 베타 버전이므로 변경될 수 있음
```

### 보안 고려사항
```
1. 액세스 토큰은 절대 공개하지 마세요
2. 환경 변수로만 관리하세요
3. .env 파일을 .gitignore에 추가하세요
4. 프로덕션에서는 더 안전한 토큰 관리 방식 사용
```

### 토큰 갱신
```ruby
# 액세스 토큰 갱신 (60일마다 필요)
# 이 기능은 별도로 구현해야 합니다
def refresh_access_token
  # Instagram Basic Display API의 토큰 갱신 로직
end
```

## 🔄 API 기반 검증 사용법

### 기존 스크래핑에서 API로 전환
```ruby
# 기존: VerifySnsJob
VerifySnsJob.new.perform(applicant.id)

# 새로운: VerifySnsApiJob
VerifySnsApiJob.new.perform(applicant.id)
```

### GoogleSheetSyncJob에서 API 사용
```ruby
# app/jobs/google_sheet_sync_job.rb에서
# 기존: VerifySnsJob.new.perform(applicant.id)
# 변경: VerifySnsApiJob.new.perform(applicant.id)
```

## 📞 문제 해결

### 자주 발생하는 오류

1. **"Invalid access token"**
   - 액세스 토큰이 만료되었거나 잘못됨
   - 새로운 토큰 생성 필요

2. **"Rate limit exceeded"**
   - API 호출 제한 초과
   - 잠시 후 다시 시도

3. **"User not found"**
   - 사용자명이 잘못되었거나 계정이 비공개
   - URL에서 사용자명 추출 확인

### API 설정 확인
```ruby
# Rails 콘솔에서 환경 변수 확인
puts ENV['INSTAGRAM_APP_ID']
puts ENV['INSTAGRAM_APP_SECRET']
puts ENV['INSTAGRAM_ACCESS_TOKEN']&.first(20) + "..."
```

이제 정확하고 안정적인 API 기반 검증이 가능합니다! 🚀