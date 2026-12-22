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

# Basılan etiketin okunması: "not found" yeniden denenir, başka hata ve özet uyuşmazlığı hemen durdurur.
index = '{"mediaType":"application/vnd.oci.image.index.v1+json","manifests":[{"platform":{"os":"linux","architecture":"amd64"}}]}'
digest = "sha256:#{Digest::SHA256.hexdigest(index)}"
stubs = <<~'BASH'
  sleep() { echo sleep >> "$RUNNER_TEMP/calls"; }
  docker() {
    echo "$3" >> "$RUNNER_TEMP/calls"
    if [[ $3 == create ]]; then touch "$RUNNER_TEMP/created"; return; fi
    if [[ $5 == *@sha256:* ]]; then printf '%s' "$INDEX"; return; fi
    if [[ ! -f $RUNNER_TEMP/created ]]; then echo "ERROR: $5: not found" >&2; return 1; fi
    echo read >> "$RUNNER_TEMP/reads"
    if (( $(wc -l < "$RUNNER_TEMP/reads") <= FAILS )); then echo "${ERROR//REF/$5}" >&2; return 1; fi
    printf '%s' "$PUSHED"
  }
BASH
missing = "ERROR: REF: not found"

examples = {
  "hemen okunuyor" => [0, missing, index, true, 0],
  "ikinci okumada geliyor" => [1, missing, index, true, 1],
  "beşinci okumada geliyor" => [4, missing, index, true, 4],
  "hiç gelmiyor" => [99, missing, index, false, 4],
  "başka hata" => [1, "ERROR: REF: denied", index, false, 0],
  "özet başka" => [0, missing, "{}", false, 0]
}

{"birlestir" => "dizin", "terfi" => "terfi", "sandbox" => "sandbox"}.each do |job, id|
  script = jobs.fetch(job).fetch("steps").find { |step| step["id"] == id }.fetch("run")
  examples.each do |name, (fails, error, pushed, success, sleeps)|
    Dir.mktmpdir do |dir|
      Dir.mkdir("#{dir}/ozetler")
      File.write("#{dir}/ozetler/#{'c' * 64}", "")
      env = {
        "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir,
        "GITHUB_OUTPUT" => "#{dir}/out", "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
        "GITHUB_SHA" => "a" * 40, "GITHUB_REPOSITORY" => "example/app", "IMAJ" => "ghcr.io/example/app",
        "ETIKETLER" => "ghcr.io/example/app:sha-aaaaaaa\n", "PLATFORMLAR" => "linux/amd64", "SAYI" => "1",
        "KAYNAK_ADRESI" => "https://github.com/example/app", "KAYNAK" => "ghcr.io/example/app:sha-bbbbbbb",
        "DOGRULANAN" => digest, "OZET" => digest,
        "INDEX" => index, "PUSHED" => pushed, "FAILS" => fails.to_s, "ERROR" => error
      }
      log, status = Open3.capture2e(env, "bash", "-c", stubs + script, unsetenv_others: true)
      slept = File.readlines("#{dir}/calls", chomp: true).count("sleep")
      unless status.success? == success && slept == sleeps
        abort "#{job} / #{name}: çıkış #{status.exitstatus}, bekleme #{slept} (beklenen #{sleeps})\n#{log}"
      end
    end
  end
end

# Sürüm etiketi: basmadan önce yalnız tam "not found" yok sayılır, başka hata hiçbir etiket basmadan durdurur;
# basılan her etiket aynı biçimde beklenir.
tagging = YAML.safe_load(File.read(File.join(__dir__, "../workflows/surum-etiketi.yml"))).fetch("jobs").fetch("etiketle")
script = tagging.fetch("steps").find { |step| step["id"] == "etiket" }.fetch("run")
stubs = <<~'BASH'
  sleep() { echo sleep >> "$RUNNER_TEMP/calls"; }
  gh() {
    case "$*" in
      *releases/tags/*) echo '{"draft":false,"prerelease":false}' ;;
      *commits/*) echo "{\"sha\":\"$COMMIT\",\"commit\":{\"tree\":{\"sha\":\"$COMMIT\"}}}" ;;
      *) printf 'v1.2.3\nv1.2.2\n' ;;
    esac
  }
  docker() {
    if [[ $3 == create ]]; then
      touch "$RUNNER_TEMP/created"
      while (( $# )); do
        if [[ $1 == --tag ]]; then echo "$2" >> "$RUNNER_TEMP/tags"; fi
        shift
      done
      return
    fi
    local ref=${*: -1}
    if [[ $ref == *:sha-* && -z $SOURCE_ERROR ]]; then printf '%s' "$INDEX"; return; fi
    if [[ $ref == *:sha-* ]]; then echo "${SOURCE_ERROR//REF/$ref}" >&2; return 1; fi
    if [[ $ref == *:tree-* ]]; then printf '%s' "$INDEX"; return; fi
    if [[ ! -f $RUNNER_TEMP/created && -n $EXISTING ]]; then printf '%s' "$EXISTING"; return; fi
    if [[ ! -f $RUNNER_TEMP/created ]]; then echo "${TAG_ERROR//REF/$ref}" >&2; return 1; fi
    echo read >> "$RUNNER_TEMP/reads"
    if (( $(wc -l < "$RUNNER_TEMP/reads") <= FAILS )); then echo "${ERROR//REF/$ref}" >&2; return 1; fi
    printf '%s' "$PUSHED"
  }
BASH

tagged = examples.map { |name, example| [name, example, {}] }
denied = "ERROR: REF: denied"
{
  "etiket okunamıyor" => [false, 2, {"TAG_ERROR" => denied}],
  "etiket yanıtı başka etiketin" => [false, 2, {"TAG_ERROR" => "ERROR: REF-other: not found"}],
  "etiket aynı imajda" => [true, 0, {"EXISTING" => index}],
  "etiket başka imajda" => [false, 0, {"EXISTING" => "{}"}],
  "kaynak okunamıyor" => [false, 2, {"SOURCE_ERROR" => denied, "AGAC_YEDEGI" => "true"}],
  "kaynak yok" => [false, 0, {"SOURCE_ERROR" => missing}],
  "kaynak yok, ağaç yedeği var" => [true, 0, {"SOURCE_ERROR" => missing, "AGAC_YEDEGI" => "true"}]
}.each { |name, (success, sleeps, extra)| tagged << [name, [0, missing, index, success, sleeps], extra] }

tagged.each do |name, (fails, error, pushed, success, sleeps), extra|
  Dir.mktmpdir do |dir|
    File.write("#{dir}/calls", "")
    File.write("#{dir}/tags", "")
    env = {
      "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir,
      "GITHUB_OUTPUT" => "#{dir}/out", "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
      "GITHUB_REPOSITORY" => "example/app", "IMAJLAR" => "ghcr.io/example/app", "ETIKET" => "v1.2.3",
      "AGAC_YEDEGI" => "false", "COMMIT" => "a" * 40,
      "INDEX" => index, "PUSHED" => pushed, "FAILS" => fails.to_s, "ERROR" => error,
      "SOURCE_ERROR" => "", "TAG_ERROR" => missing, "EXISTING" => ""
    }.merge(extra)
    log, status = Open3.capture2e(env, "bash", "-c", stubs + script, unsetenv_others: true)
    slept = File.readlines("#{dir}/calls", chomp: true).count("sleep")
    tags = File.readlines("#{dir}/tags", chomp: true).map { |tag| tag.split(":").last }
    output = File.exist?("#{dir}/out") ? File.read("#{dir}/out") : ""
    expected = extra.empty? || success ? %w[v1.2.3 v1.2 v1 latest] : []
    unless status.success? == success && slept == sleeps && tags == expected &&
           output == (success ? "digest=#{digest}\n" : "")
      abort "sürüm etiketi / #{name}: çıkış #{status.exitstatus}, bekleme #{slept} (beklenen #{sleeps}), etiketler #{tags.inspect}\n#{log}"
    end
  end
end
