# Gerçek adımları çevrimdışı çalıştır. Okunamayan etiket derlemeye izin vermemeli,
# sandbox taşınmamalı. Mevcut sandbox imajı örnekte daha yeni bir commit'e ait.
require "digest"
require "open3"
require "tmpdir"
require "yaml"

jobs = YAML.safe_load(File.read(File.join(__dir__, "../workflows/ghcr-yayin.yml"))).fetch("jobs")
stubs = <<~'BASH'
  git() { echo "$GITHUB_SHA"; }
  gh() { echo ahead; }
  sleep() { echo sleep >> "$RUNNER_TEMP/calls"; }
  docker() {
    echo "$3" >> "$RUNNER_TEMP/calls"
    if [[ $3 == create ]]; then touch "$RUNNER_TEMP/created"; return; fi
    if [[ -f $RUNNER_TEMP/created ]]; then printf '{}'; return; fi
    if [[ $ERROR == blank ]]; then printf ' '; return; fi
    if [[ $ERROR == existing ]]; then
      echo '{"annotations":{"org.opencontainers.image.revision":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}}'
      return
    fi
    echo "${ERROR//REF/$5}" >&2
    return 1
  }
BASH

cases = {
  "ERROR: REF: not found" => :missing,
  "existing" => :existing,
  "ERROR: token service: 404 Not Found" => :unknown,
  "ERROR: REF: manifest unknown" => :unknown,
  "ERROR: REF: denied" => :unknown,
  "ERROR: REF: timeout" => :unknown,
  "ERROR: REF: 503" => :unknown,
  "ERROR: REF-other: not found" => :unknown,
  "ERROR: other/REF: not found" => :unknown,
  "ERROR: timeout\nERROR: REF: not found" => :unknown,
  "ERROR: REF: not found\nERROR: timeout" => :unknown
}

{"hazirlik" => "karar", "sandbox" => "sandbox"}.each do |job, id|
  script = jobs.fetch(job).fetch("steps").find { |step| step["id"] == id }.fetch("run")
  examples = job == "sandbox" ? cases.merge("blank" => :blank) : cases
  examples.each do |error, result|
    Dir.mktmpdir do |dir|
      env = {
        "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir,
        "GITHUB_OUTPUT" => "#{dir}/out", "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
        "GITHUB_SHA" => "a" * 40, "GITHUB_REF" => "refs/heads/main", "GITHUB_EVENT_NAME" => "push",
        "GITHUB_REPOSITORY" => "example/app", "IMAJ" => "ghcr.io/example/app", "PLATFORMLAR" => "linux/amd64",
        "OZET" => "sha256:#{Digest::SHA256.hexdigest('{}')}", "EK_ETIKETLER" => "", "DENEME" => "false", "ERROR" => error
      }
      log, status = Open3.capture2e(env, "bash", "-c", stubs + script, unsetenv_others: true)
      calls = File.readlines("#{dir}/calls", chomp: true)
      expected = result == :unknown ? %w[inspect sleep inspect sleep inspect] : %w[inspect]
      expected += %w[create inspect] if job == "sandbox" && result == :missing
      success = result == :missing || (result == :existing && job == "sandbox")
      unless calls == expected && status.success? == success
        abort "#{job} / #{error.inspect}: çıkış #{status.exitstatus}, çağrılar #{calls.inspect}\n#{log}"
      end
    end
  end
end
