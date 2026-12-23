# Load from the existing Fastfile after its Apple API setup. No credentials live here.
require "json"

module PushCallTestFlight
  APP_ID = "6851235269"
  BUNDLE_ID = "com.rookiei1.pushcall"
  READY_STATES = %w[READY_FOR_BETA_TESTING IN_BETA_TESTING].freeze
  ACCEPTED_TESTER_STATES = %w[ACCEPTED INSTALLED].freeze

  def self.check(version: "1.0", build_number: nil, owner_email: nil,
                 group_id: nil, assign: false, create_owner_group: false)
    app = Spaceship::ConnectAPI::App.get(app_id: APP_ID, includes: nil)
    raise "PushCall App Store Connect identity mismatch" unless app &&
      app.id.to_s == APP_ID && app.bundle_id == BUNDLE_ID

    builds = Spaceship::ConnectAPI::Build.all(
      app_id: APP_ID, version: version, build_number: build_number,
      platform: Spaceship::ConnectAPI::Platform::IOS, sort: "-uploadedDate"
    )
    build = builds.first
    raise "No existing PushCall iOS build matched; nothing was uploaded" unless build
    raise "Ambiguous exact build number" if build_number && builds.length != 1
    raise "PushCall build identity mismatch" unless build.app_id.to_s == APP_ID &&
      build.bundle_id == BUNDLE_ID && build.app_version == version

    internal = app.get_beta_groups.select { |g| g.is_internal_group == true }
    owner_email = owner_email.to_s.strip
    identity_source = owner_email.empty? ? "unknown" : "observed_owner_input"
    holder = nil
    if owner_email.empty?
      # This is the Apple team account holder, not the GitHub repository owner.
      begin
        holders = Spaceship::ConnectAPI::User.all(includes: nil)
          .select { |u| (u.roles || []).include?("ACCOUNT_HOLDER") }
        holder = holders.first if holders.length == 1
        if holder
          owner_email = [holder.username, holder.email].map { |s| s.to_s.strip }
            .find { |s| s.include?("@") }.to_s
          identity_source = "asc_account_holder" unless owner_email.empty?
        end
      rescue StandardError
        # A key without Users access still permits the read-only build report.
        # Never fall back to another user or infer an email address.
      end
    end
    owner = nil
    unless owner_email.empty?
      # The caller supplies an Apple ID already observed to belong to the user.
      # The GitHub login is not evidence of this identity.
      owners = app.get_beta_testers(filter: { email: owner_email }, includes: "betaGroups")
        .select { |t| t.email.to_s.casecmp?(owner_email) && t.is_deleted != true }
      raise "Multiple testers matched the verified owner identity" if owners.length > 1
      owner = owners.first
    end

    # Only an Apple-verified account holder can bootstrap their own group.
    # Prefer their existing team beta tester, even if not yet linked to this app.
    setup_performed = false
    if assign == true && create_owner_group == true && holder && !owner_email.empty? && internal.empty?
      if owner.nil?
        existing = Spaceship::ConnectAPI::BetaTester.all(filter: { email: owner_email }, includes: "betaGroups")
          .select { |t| t.email.to_s.casecmp?(owner_email) && t.is_deleted != true }
        raise "Multiple account-holder beta tester records" if existing.length > 1
        owner = existing.first
      end
      group = app.create_beta_group(
        group_name: "PushCall Owner", is_internal_group: true,
        public_link_enabled: false, has_access_to_all_builds: false
      )
      raise "Apple did not create the intended internal group" unless group &&
        group.is_internal_group == true && group.public_link_enabled != true
      if owner
        group.add_beta_testers(beta_tester_ids: [owner.id])
      else
        # Apple's verified ACCOUNT_HOLDER is the sole authorized recipient.
        Spaceship::ConnectAPI.post_beta_tester_assignment(
          beta_group_ids: [group.id], attributes: {
            email: owner_email, firstName: holder.first_name, lastName: holder.last_name
          }
        )
      end
      setup_performed = true
      3.times do |attempt|
        internal = app.get_beta_groups.select { |g| g.is_internal_group == true }
        owners = app.get_beta_testers(filter: { email: owner_email }, includes: "betaGroups")
          .select { |t| t.email.to_s.casecmp?(owner_email) && t.is_deleted != true }
        owner = owners.first if owners.length == 1
        break if owner && (owner.beta_groups || []).any? { |g| g.id.to_s == group.id.to_s }
        sleep(2) if attempt < 2
      end
      raise "Owner membership not confirmed after group setup; do not repeat invitation" unless owner &&
        (owner.beta_groups || []).any? { |g| g.id.to_s == group.id.to_s }
    end

    memberships = owner ? (owner.beta_groups || []).map { |g| g.id.to_s } : []
    candidates = internal.select { |g| memberships.include?(g.id.to_s) }
    candidates = candidates.select { |g| g.id.to_s == group_id.to_s } if group_id
    selected = candidates.length == 1 ? candidates.first : nil
    state = build.build_beta_detail&.internal_build_state
    ready = build.processing_state == "VALID" && build.expired != true &&
      READY_STATES.include?(state)

    report = {
      app_id: APP_ID, bundle_id: BUNDLE_ID, version: build.app_version,
      build_number: build.version, build_id: build.id,
      processing_state: build.processing_state, internal_build_state: state,
      expired: build.expired, minimum_ios: build.min_os_version,
      device_install_verified: false,
      internal_groups: internal.map do |g|
        { id: g.id, name: g.name, all_builds: g.has_access_to_all_builds,
          verified_owner_is_member: memberships.include?(g.id.to_s) }
      end,
      owner_identity_provided: !owner_email.empty?, owner_identity_source: identity_source,
      owner_tester_found: !owner.nil?, owner_tester_state: owner&.beta_tester_state,
      owner_tester_state_scope: "betaTester resource; per-app acceptance is not separately exposed here",
      selected_group_id: selected&.id,
      assignment_requested: assign == true, assignment_performed: false,
      owner_group_setup_performed: setup_performed
    }

    # Missing/ambiguous identity only produces a report. Never create a tester,
    # invite an address, create a group, or choose another person's group.
    unless selected
      report[:blocker] = if owner_email.empty?
                           "Owner Apple ID is unknown; identity was not guessed"
                         elsif owner.nil?
                           "Verified owner is not an existing PushCall beta tester"
                         elsif candidates.empty?
                           "Verified owner has no matching existing PushCall internal group"
                         else
                           "Multiple owner internal groups; provide the intended group_id"
                         end
      report[:owner_can_install] = false
      return report
    end

    linked = selected.fetch_builds.any? { |item| item.id.to_s == build.id.to_s }
    if assign == true && !linked
      unless ready
        report[:blocker] = "Build is not ready for internal testing; assignment was skipped"
        report[:owner_can_install] = false
        return report
      end
      build.add_beta_groups(beta_groups: [selected])
      report[:assignment_performed] = true
      # Re-read Apple's group relationship instead of trusting a successful POST.
      3.times do |attempt|
        linked = selected.fetch_builds.any? { |item| item.id.to_s == build.id.to_s }
        break if linked
        sleep(2) if attempt < 2
      end
    end

    fresh = Spaceship::ConnectAPI::Build.get(build_id: build.id)
    fresh_state = fresh.build_beta_detail&.internal_build_state
    report[:processing_state] = fresh.processing_state
    report[:internal_build_state] = fresh_state
    report[:group_build_relationship_verified] = linked
    report[:owner_can_install] = linked && fresh.processing_state == "VALID" &&
      fresh.expired != true && READY_STATES.include?(fresh_state) &&
      ACCEPTED_TESTER_STATES.include?(owner.beta_tester_state)
    report
  end
end
