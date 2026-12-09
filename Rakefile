# frozen_string_literal: true

require 'rake/testtask'
require 'fileutils'
require_relative 'lib/pomodoro/app_bundle'

Rake::TestTask.new(:test) do |t|
  t.libs << 'lib'
  t.pattern = 'test/**/*_test.rb'
end

task default: :test

desc 'Build build/Pomodoro.app (macOS)'
task :app do
  path = Pomodoro::AppBundle.new(File.join(__dir__, 'build')).build
  puts "Built #{path}"
end

desc 'Build Pomodoro.app and install it into ~/Applications (macOS)'
task install: :app do
  apps_dir = File.join(Dir.home, 'Applications')
  FileUtils.mkdir_p(apps_dir)
  target = File.join(apps_dir, 'Pomodoro.app')
  FileUtils.rm_rf(target)
  FileUtils.cp_r(File.join(__dir__, 'build', 'Pomodoro.app'), apps_dir)
  FileUtils.touch(target)
  puts "Installed #{target} - find it in Launchpad or Spotlight as \"Pomodoro\""
end
