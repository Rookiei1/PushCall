# Offline behavior checks. Run with Ruby; no fastlane, network or secrets needed.
require "ostruct"
require_relative "verify_testflight"

module Spaceship
  module ConnectAPI
    module Platform
      IOS = "IOS"
    end
    class App
      def self.get(**args)
        raise "Unscoped app request" unless args[:app_id] == "6851235269"
        $fixture[:app]
      end
    end
    class Build
      def self.all(**args)
        raise "Unscoped build request" unless args[:app_id] == "6851235269" && args[:platform] == "IOS"
        [$fixture[:build]]
      end
      def self.get(**args)
        raise "Wrong build lookup" unless args[:build_id] == "build-1"
        $fixture[:build]
      end
    end
    class User
      def self.all(**_args)
        $fixture[:holders]
      end
    end
    class BetaTester
      def self.all(**args)
        $fixture[:testers].select { |t| t.email == args[:filter][:email] }
      end
    end
    def self.post_beta_tester_assignment(beta_group_ids:, attributes:)
      $fixture[:mutations] << [:create_tester, attributes[:email], beta_group_ids]
      tester = OpenStruct.new(id: "holder-tester", email: attributes[:email], is_deleted: false,
        beta_groups: $fixture[:groups].select { |g| beta_group_ids.include?(g.id) }, beta_tester_state: "INVITED")
      $fixture[:testers] << tester
    end
  end
end

class FakeGroup < OpenStruct
  def fetch_builds
    linked ? [$fixture[:build]] : []
  end
  def add_beta_testers(beta_tester_ids:)
    $fixture[:mutations] << [:add_tester, beta_tester_ids, id]
    $fixture[:testers].select { |t| beta_tester_ids.include?(t.id) }.each { |t| t.beta_groups << self }
  end
end

class FakeBuild < OpenStruct
  def add_beta_groups(beta_groups:)
    $fixture[:mutations] << [:assign_build, beta_groups.map(&:id)]
    beta_groups.each { |g| g.linked = true }
  end
end

class FakeApp < OpenStruct
  def get_beta_groups
    $fixture[:groups]
  end
  def get_beta_testers(filter:, includes:)
    $fixture[:testers].select { |t| t.email == filter[:email] && !t.beta_groups.empty? }
  end
  def create_beta_group(**args)
    raise "Must create a private internal group" unless args[:is_internal_group] && args[:public_link_enabled] == false
    $fixture[:mutations] << [:create_group, id]
    group = FakeGroup.new(id: "new-owner-group", name: args[:group_name], is_internal_group: true,
      public_link_enabled: false, has_access_to_all_builds: false, linked: false)
    $fixture[:groups] << group
    group
  end
end

def fixture
  group = FakeGroup.new(id: "owner-group", name: "Owner", is_internal_group: true,
    public_link_enabled: false, has_access_to_all_builds: false, linked: false)
  $fixture = {
    app: FakeApp.new(id: "6851235269", bundle_id: "com.rookiei1.pushcall"),
    build: FakeBuild.new(id: "build-1", app_id: "6851235269", bundle_id: "com.rookiei1.pushcall",
      app_version: "1.0", version: "3", processing_state: "VALID", expired: false, min_os_version: "26.1",
      build_beta_detail: OpenStruct.new(internal_build_state: "READY_FOR_BETA_TESTING")),
    holders: [OpenStruct.new(id: "holder-user", username: "owner@example.invalid", email: "owner@example.invalid",
      roles: ["ACCOUNT_HOLDER"], first_name: "Owner", last_name: "Test")],
    testers: [OpenStruct.new(id: "owner-tester", email: "owner@example.invalid", is_deleted: false,
      beta_groups: [group], beta_tester_state: "ACCEPTED")],
    groups: [group], mutations: []
  }
end

def assert(condition, message)
  raise message unless condition
end

fixture
$fixture[:holders] = []
r = PushCallTestFlight.check(assign: true, create_owner_group: true)
assert($fixture[:mutations].empty? && !r[:owner_can_install], "Unknown identity must never invite or assign")

fixture
$fixture[:holders].first.username = nil
$fixture[:holders].first.email = nil
$fixture[:groups] = []
r = PushCallTestFlight.check(assign: true, create_owner_group: true)
assert($fixture[:mutations].empty? && !r[:owner_can_install], "Holder without an email must never invite an empty address")

%w[PROCESSING EXPIRED].each do |state|
  fixture
  $fixture[:build].processing_state = "PROCESSING" if state == "PROCESSING"
  $fixture[:build].expired = true if state == "EXPIRED"
  r = PushCallTestFlight.check(assign: true)
  assert(!r[:owner_can_install] && $fixture[:mutations].empty?, "Unready/expired build must not be assigned or installable")
end

fixture
$fixture[:app].id = "other-app"
begin
  PushCallTestFlight.check(assign: true, create_owner_group: true)
  raise "Wrong app unexpectedly accepted"
rescue RuntimeError => error
  assert(error.message.include?("identity mismatch"), "Must reject wrong app identity")
end
assert($fixture[:mutations].empty?, "Wrong app must never receive a mutation")

fixture
$fixture[:testers].first.email = "someone-else@example.invalid"
$fixture[:groups].first.is_internal_group = false
r = PushCallTestFlight.check(assign: true)
assert($fixture[:mutations].empty? && !r[:owner_can_install], "Never assign another tester or an external group")

fixture
r = PushCallTestFlight.check(assign: true)
assert(r[:owner_can_install], "Valid accepted owner build should be eligible")
assert($fixture[:mutations] == [[:assign_build, ["owner-group"]]], "Assign only owner group")
assert(r[:device_install_verified] == false, "API eligibility does not prove device installation")

fixture
$fixture[:testers] = []
$fixture[:groups] = []
r = PushCallTestFlight.check(assign: true, create_owner_group: true)
assert($fixture[:mutations].include?([:create_tester, "owner@example.invalid", ["new-owner-group"]]),
  "Group bootstrap may invite only the Apple-verified account holder")
assert(!$fixture[:mutations].flatten.include?("someone-else@example.invalid"), "No other person may be invited")
assert(!r[:owner_can_install], "An invited owner must not be reported accepted")

puts "PushCall TestFlight identity, readiness and assignment checks passed."
