# config/schedule.rb
# 
# Use this file to easily define all of your cron jobs.
# 
# It's helpful, but not entirely necessary to understand cron before proceeding.
# http://en.wikipedia.org/wiki/Cron

# Example:
#
# set :output, "/path/to/my/cron.log"
#
# every 2.hours do
#   command "/usr/bin/some_great_command"
#   runner "MyModel.some_method"
#   rake "some:great:rake:task"
# end
#
# every 4.days do
#   runner "AnotherModel.prune_old_records"
# end

# Learn more: http://github.com/javan/whenever

# 매분마다 활성 캠페인들의 구글 시트 동기화 시작
every 1.minute do
  runner "Campaign.active.find_each { |c| GoogleSheetSyncJob.perform_later(c.id) }"
end

# 매일 오전 9시에 통계 리포트 생성
every 1.day, at: '9:00 am' do
  runner "DailyReportJob.perform_later"
end

# 매주 월요일 오전 10시에 주간 통계 정리
every :monday, at: '10:00 am' do
  runner "WeeklyCleanupJob.perform_later"
end