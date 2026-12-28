# Gerçek adımları çevrimdışı çalıştır. Okunamayan etiket derlemeye izin vermemeli,
# sandbox taşınmamalı. Mevcut sandbox imajı örnekte daha yeni bir commit'e ait.
require "digest"
require "open3"
require "tmpdir"
require "yaml"

workflow = YAML.safe_load(File.read(File.join(__dir__, "../workflows/ghcr-yayin.yml")))
jobs = workflow.fetch("jobs")
# Basılan etiketi okuyan işlev iki iş akışında da aynı metindir.
reader = workflow.fetch("env").fetch("ETIKET_OKUMA")
tag_workflow = YAML.safe_load(File.read(File.join(__dir__, "../workflows/surum-etiketi.yml")))
tag_workflow.fetch("env").fetch("ETIKET_OKUMA") == reader or abort "ETIKET_OKUMA iki iş akışında farklı"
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
        "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir, "ETIKET_OKUMA" => reader,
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

# Hangi etiket hemen basılır, hangisi sınavı bekler: "denendi" diyenler (tree-, production) bekler.
sha = "a" * 40
script = jobs.fetch("hazirlik").fetch("steps").find { |step| step["id"] == "karar" }.fetch("run")
{
  "main" => ["", %w[sha-aaaaaaa], []],
  "main " => ["tam-sha agac", ["sha-aaaaaaa", sha], ["tree-#{sha}"]],
  "production" => ["tam-sha agac", ["sha-aaaaaaa", sha], ["production", "tree-#{sha}"]]
}.each do |branch, (extra, now, later)|
  Dir.mktmpdir do |dir|
    env = {
      "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir, "ETIKET_OKUMA" => reader,
      "GITHUB_OUTPUT" => "#{dir}/out", "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
      "GITHUB_SHA" => sha, "GITHUB_REF" => "refs/heads/#{branch.strip}", "GITHUB_EVENT_NAME" => "push",
      "GITHUB_REPOSITORY" => "example/app", "IMAJ" => "ghcr.io/example/app", "PLATFORMLAR" => "linux/amd64",
      "EK_ETIKETLER" => extra, "DENEME" => "false", "ERROR" => "ERROR: REF: not found"
    }
    log, status = Open3.capture2e(env, "bash", "-c", stubs + script, unsetenv_others: true)
    lists = %w[etiketler sinav_etiketleri].map do |name|
      File.read("#{dir}/out")[/^#{name}<<ETIKETLER_SONU\n(.*?)^ETIKETLER_SONU$/m, 1].lines.map { |tag| tag.chomp.split(":").last }
    end
    unless status.success? && lists == [now, later]
      abort "etiket bölüşümü / #{branch}: #{lists.inspect}, beklenen #{[now, later].inspect}\n#{log}"
    end
  end
end

# Sınav: yalnız bu commit'in push, elle ya da zamanlanmış koşusunda gate işi yeşilse geçer. Sahte gh süzgeci jq'yla gerçekten
# uygular; sleep, SECONDS'ı ilerletir. RUNS her sorguda bir satır: "olay durum gate-sonucu"; son satır kalır.
script = jobs.fetch("sinav").fetch("steps").find { |step| step["id"] == "sinav" }.fetch("run")
gate_stubs = <<~'BASH'
  sleep() { SECONDS=$((SECONDS + $1)); }
  gh() {
    local path='' query='' n state event status result
    while (( $# )); do
      case $1 in --jq) query=$2; shift ;; repos/*) path=$1 ;; esac
      shift
    done
    if [[ $path == */jobs* ]]; then
      result=$(<"$RUNNER_TEMP/gate")
      if [[ $result == hata ]]; then echo "HTTP 502" >&2; return 1; fi
      jq -n --arg r "$result" '{jobs: [{name: "test (0)", conclusion: "success"}, {name: "gate", conclusion: $r}]}' | jq -r "$query"
      return
    fi
    if [[ $path == *"checks.yml/runs?per_page=100" ]]; then
      # Süzgeçsiz liste: başka commit'in yeşil koşusu hep var; BACKUP doluysa bu commit'inki de.
      jq -n --arg h "$GITHUB_SHA" --arg b "$BACKUP" '{workflow_runs: ([{id: 8, event: "push", status: "completed", head_sha: ("b" * 40)}]
        + if $b == "" then [] else [{id: 7, event: "push", status: "completed", head_sha: $h}] end)}' | jq -r "$query"
      echo "$BACKUP" > "$RUNNER_TEMP/gate"
      return
    fi
    [[ $path == *"checks.yml/runs?head_sha=$GITHUB_SHA&"* ]] || { echo "beklenmeyen yol: $path" >&2; exit 9; }
    echo x >> "$RUNNER_TEMP/polls"
    n=$(wc -l < "$RUNNER_TEMP/polls")
    state=$(sed -n "${n// /}p" <<<"$RUNS"); [[ -n $state ]] || state=$(tail -n 1 <<<"$RUNS")
    read -r event status result <<<"$state"
    if [[ $event == hata ]]; then echo "HTTP 502" >&2; return 1; fi
    echo "${result:-}" > "$RUNNER_TEMP/gate"
    if [[ $event == yok ]]; then echo '{"workflow_runs":[]}' | jq -r "$query"; return; fi
    jq -n --arg e "$event" --arg s "$status" --arg h "$GITHUB_SHA" '{workflow_runs: [{id: 7, event: $e, status: $s, head_sha: $h}]}' | jq -r "$query"
  }
BASH
{
  "yeşil" => ["push completed success", true, 1],
  "sürüyor, sonra yeşil" => ["push in_progress null\npush completed success", true, 2],
  "kırmızı" => ["push completed failure", false, 1],
  "iptal" => ["push completed cancelled", false, 1],
  "atlanmış" => ["push completed skipped", false, 1],
  "sürüyor, sonra kırmızı" => ["push in_progress null\npush completed failure", false, 2],
  "elle koşu yeşil" => ["workflow_dispatch completed success", true, 1],
  "yalnız PR koşusu yeşil" => ["pull_request completed success", false, 11],
  "geç başlıyor" => ["yok\nyok\npush completed success", true, 3],
  "hiç başlamıyor" => ["yok", false, 11],
  "API bir kez düşüyor" => ["hata\npush completed success", true, 2],
  "işler bir kez okunamıyor" => ["push completed hata\npush completed success", true, 2],
  "hiç bitmiyor" => ["push in_progress null", false, 51],
  "çağıran bekledi" => ["push completed failure", true, 0, ""],
  "süzgeç koşuyu göstermiyor, yedek liste yeşil" => ["yok", true, 1, nil, "success"],
  "süzgeç koşuyu göstermiyor, yedek liste kırmızı" => ["yok", false, 1, nil, "failure"]
}.each do |name, (runs, success, polls, workflow, backup)|
  Dir.mktmpdir do |dir|
    env = {
      "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir, "ETIKET_OKUMA" => reader, "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
      "GITHUB_SHA" => sha, "GITHUB_REPOSITORY" => "example/app",
      "GATE_IS_AKISI" => workflow || "checks.yml", "GATE_ISI" => "gate", "RUNS" => runs, "BACKUP" => backup.to_s,
      "GITHUB_REF" => "refs/heads/main"
    }
    log, status = Open3.capture2e(env, "bash", "-c", gate_stubs + script, unsetenv_others: true)
    asked = File.exist?("#{dir}/polls") ? File.readlines("#{dir}/polls").size : 0
    unless status.success? == success && asked == polls
      abort "sinav / #{name}: çıkış #{status.exitstatus}, sorgu #{asked} (beklenen #{polls})\n#{log}"
    end
  end
end

# Hotfix etiketi yalnız commit hâlâ production'ın başıysa ilerler; okunamayan dal da durdurur.
script = jobs.fetch("etiketle").fetch("steps").find { |step| step["id"] == "etiketle" }.fetch("run")
head_stubs = <<~'BASH'
  gh() { if [[ $HEAD == hata ]]; then echo "HTTP 502" >&2; return 1; fi; echo "$HEAD"; }
  docker() { if [[ $3 == create ]]; then touch "$RUNNER_TEMP/created"; else printf '{}'; fi; }
BASH
{
  "baş" => ["production", sha, true],
  "dal ilerlemiş" => ["production", "b" * 40, false],
  "dal okunamıyor" => ["production", "hata", false],
  "main" => ["main", "b" * 40, true]
}.each do |name, (branch, head, success)|
  Dir.mktmpdir do |dir|
    env = {
      "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir, "ETIKET_OKUMA" => reader, "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
      "GITHUB_SHA" => sha, "GITHUB_REPOSITORY" => "example/app", "GITHUB_REF" => "refs/heads/#{branch}", "HEAD" => head,
      "IMAJ" => "ghcr.io/example/app", "OZET" => "sha256:#{Digest::SHA256.hexdigest('{}')}", "ETIKETLER" => "ghcr.io/example/app:x\n"
    }
    log, status = Open3.capture2e(env, "bash", "-c", head_stubs + script, unsetenv_others: true)
    unless status.success? == success && File.exist?("#{dir}/created") == success
      abort "etiketle / #{name}: çıkış #{status.exitstatus}\n#{log}"
    end
  end
end

# Terfi ve production kancası da öyle: dalın ucu başka bir commit'teyse ya da üç denemede okunamıyorsa hiçbir şey değişmez.
terfi = jobs.fetch("terfi").fetch("steps").find { |step| step["id"] == "terfi" }
kanca = jobs.fetch("kanca").fetch("steps").find { |step| step["name"] == "Dokploy kancası (production)" }
[terfi, kanca].each { |step| step["env"]["GH_TOKEN"] == "${{ github.token }}" or abort "#{step['name']}: GH_TOKEN yok" }
jobs.fetch("kanca").fetch("permissions") == {"contents" => "read"} or abort "kanca: dalın ucunu okuyacak izin yok"
moved = %w[ghcr.io/example/app:sha-aaaaaaa ghcr.io/example/app:production]
head_stubs = <<~'BASH'
  sleep() { :; }
  gh() {
    [[ $2 == repos/example/app/git/ref/heads/production ]] || { echo "beklenmeyen çağrı: gh $*" >&2; return 9; }
    echo x >> "$RUNNER_TEMP/reads"
    if (( $(wc -l < "$RUNNER_TEMP/reads") <= FAILS )); then echo "HTTP 502" >&2; return 1; fi
    echo "$HEAD"
  }
  docker() {
    if [[ $3 != create ]]; then printf '{}'; return; fi
    while (( $# )); do
      if [[ $1 == --tag ]]; then echo "$2" >> "$RUNNER_TEMP/moved"; fi
      shift
    done
  }
  curl() { echo kanca >> "$RUNNER_TEMP/moved"; }
BASH
{terfi => moved, kanca => %w[kanca]}.each do |step, changes|
  {
    "baş" => [sha, 0, true, ""],
    "bir kez okunamıyor" => [sha, 1, true, "HTTP 502"],
    "dal ilerlemiş" => ["b" * 40, 0, false, "production artık #{'b' * 40} commit'inde"],
    "dal okunamıyor" => [sha, 99, false, "production dalının ucu okunamadı"]
  }.each do |name, (head, fails, success, message)|
    Dir.mktmpdir do |dir|
      env = {
        "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir, "ETIKET_OKUMA" => reader, "PRODUCTION_UCU" => workflow["env"]["PRODUCTION_UCU"].to_s,
        "GITHUB_OUTPUT" => "#{dir}/out", "GITHUB_STEP_SUMMARY" => "#{dir}/summary", "GITHUB_SHA" => sha,
        "GITHUB_REPOSITORY" => "example/app", "GITHUB_REF" => "refs/heads/production", "HEAD" => head, "FAILS" => fails.to_s,
        "IMAJ" => "ghcr.io/example/app", "DOGRULANAN" => "sha256:#{Digest::SHA256.hexdigest('{}')}", "KAYNAK" => "ghcr.io/example/app:sha-bbbbbbb",
        "ETIKETLER" => moved.join("\n"), "PLATFORMLAR" => "linux/amd64", "KANCA" => "https://example.invalid"
      }
      log, status = Open3.capture2e(env, "bash", "-c", head_stubs + step.fetch("run"), unsetenv_others: true)
      changed = File.exist?("#{dir}/moved") ? File.readlines("#{dir}/moved", chomp: true) : []
      unless status.success? == success && changed == (success ? changes : []) && log.b.include?(message.b)
        abort "#{step['name']} / #{name}: çıkış #{status.exitstatus}, değişen #{changed.inspect}\n#{log}"
      end
    end
  end
end

# Etiketi ya da kancayı oynatan her iş sınavı bekler.
{"etiketle" => "sinav", "sandbox" => "sinav", "kanca" => "etiketle"}.each do |job, gate|
  definition = jobs.fetch(job)
  unless definition.fetch("needs").include?(gate) && definition.fetch("if").include?("needs.#{gate}.result == 'success'")
    abort "#{job} işi #{gate} işini beklemiyor"
  end
end

# Önbelleksiz aşama: BuildKit tanımadığı adı sessizce yok sayar, bu yüzden ad son aşamanınki değilse iş durur.
build = jobs.fetch("derle").fetch("steps")
check = build.index { |step| step["id"] == "asama" } or abort "derle: önbelleksiz aşama adımı yok"
compile = build.index { |step| step["id"] == "derleme" }
unless check < compile && build[check]["if"] == "${{ inputs.onbelleksiz_asama != '' }}" &&
       build[compile]["with"]["no-cache-filters"] == "${{ inputs.onbelleksiz_asama }}"
  abort "derle: önbelleksiz aşama derlemeden önce denetlenmiyor ya da derlemeye geçmiyor"
end
stage_stubs = <<~'BASH'
  docker() {
    [[ "$*" == "buildx build --call=targets,format=json --file app/Dockerfile app" ]] || { echo "beklenmeyen çağrı: $*" >&2; return 9; }
    if [[ $TARGETS == hata ]]; then echo "ERROR: dockerfile parse error" >&2; return 1; fi
    printf '%s' "$TARGETS"
  }
BASH
named = '{"targets":[{"name":"builder","base":"golang"},{"name":"son","default":true,"base":"alpine"}],"sources":["Rg=="]}'
unnamed = '{"targets":[{"name":"builder","base":"golang"},{"default":true,"base":"alpine"}],"sources":["Rg=="]}'
{
  "son aşama" => ["son", named, true, ""],
  "ad Dockerfile'da yok" => ["runner", named, false, "son aşamanın adı değil"],
  "aşama var ama son değil" => ["builder", named, false, "son aşamanın adı değil"],
  "son aşama adsız" => ["son", unnamed, false, "son aşaması adsız"],
  "iki ad" => ["builder,son", named, false, "tek bir aşama adı"],
  "büyük harf" => ["Son", named, false, "tek bir aşama adı"],
  "Dockerfile okunamıyor" => ["son", "hata", false, "parse error"]
}.each do |name, (stage, targets, success, message)|
  Dir.mktmpdir do |dir|
    env = {
      "PATH" => ENV.fetch("PATH"), "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
      "ASAMA" => stage, "TARGETS" => targets, "BAGLAM" => "app", "DOCKERFILE" => "app/Dockerfile"
    }
    log, status = Open3.capture2e(env, "bash", "-c", stage_stubs + build[check].fetch("run"), unsetenv_others: true)
    unless status.success? == success && log.b.include?(message.b)
      abort "önbelleksiz aşama / #{name}: çıkış #{status.exitstatus}\n#{log}"
    end
  end
end

# Basılan etiketin okunması: "not found" ve etiketin eski özeti yeniden denenir, süre dolunca iş iki özeti de yazıp durur;
# başka hata hemen durdurur.
index = '{"mediaType":"application/vnd.oci.image.index.v1+json","manifests":[{"platform":{"os":"linux","architecture":"amd64"}}]}'
digest = "sha256:#{Digest::SHA256.hexdigest(index)}"
old = '{"mediaType":"application/vnd.oci.image.index.v1+json","manifests":[{"platform":{"os":"linux","architecture":"amd64"}}],"eski":1}'
old_digest = "sha256:#{Digest::SHA256.hexdigest(old)}"
stubs = <<~'BASH'
  gh() { echo "$GITHUB_SHA"; }
  sleep() { echo sleep >> "$RUNNER_TEMP/calls"; }
  docker() {
    echo "$3" >> "$RUNNER_TEMP/calls"
    if [[ $3 == create ]]; then
      touch "$RUNNER_TEMP/created"
      while (( $# )); do
        if [[ $1 == --metadata-file ]]; then printf '%s' "$METADATA" > "$2"; fi
        shift
      done
      return
    fi
    if [[ $5 == *@sha256:* ]]; then printf '%s' "$INDEX"; return; fi
    if [[ ! -f $RUNNER_TEMP/created ]]; then echo "ERROR: $5: not found" >&2; return 1; fi
    echo read >> "$RUNNER_TEMP/reads"
    if (( $(wc -l < "$RUNNER_TEMP/reads") > FAILS )); then printf '%s' "$INDEX"; return; fi
    if [[ $ERROR == eski ]]; then printf '%s' "$OLD"; return; fi
    echo "${ERROR//REF/$5}" >&2
    return 1
  }
BASH
missing = "ERROR: REF: not found"

examples = {
  "hemen okunuyor" => [0, missing, true, 0, ""],
  "ikinci okumada geliyor" => [1, missing, true, 1, ""],
  "yedinci okumada geliyor" => [6, missing, true, 6, ""],
  "hiç gelmiyor" => [99, missing, false, 6, "beklenen #{digest}, okunan not found"],
  "iki kez eski, sonra yeni" => [2, "eski", true, 2, "beklenen #{digest}, okunan #{old_digest}"],
  "hep eski" => [99, "eski", false, 6, "(okuma 7/7): beklenen #{digest}, okunan #{old_digest}"],
  "başka hata" => [1, "ERROR: REF: denied", false, 0, "denied"]
}
metadata = %({"containerimage.descriptor":{"digest":"#{digest}"}})
unreadable = "basılan dizinin özeti okunamadı"
merge_examples = examples.merge(
  "özet dosyası boş" => [0, missing, false, 0, unreadable, ""],
  "özet dosyasında alan yok" => [0, missing, false, 0, unreadable, "{}"]
)

scripts = {"birlestir" => "dizin", "terfi" => "terfi", "etiketle" => "etiketle", "sandbox" => "sandbox"}.to_h do |job, id|
  [job, jobs.fetch(job).fetch("steps").find { |step| step["id"] == id }.fetch("run")]
end
# API belge sayfasının terfisi de aynı okumayı kullanır (işlevi ghcr-yayin.yml'den alır).
docs = YAML.safe_load(File.read(File.join(__dir__, "../workflows/api-docs-terfi.yml")))
scripts["api-docs"] = docs.fetch("jobs").fetch("terfi").fetch("steps").find { |step| step["id"] == "production" }.fetch("run")

scripts.each do |job, script|
  (job == "birlestir" ? merge_examples : examples).each do |name, (fails, error, success, sleeps, message, written)|
    Dir.mktmpdir do |dir|
      Dir.mkdir("#{dir}/ozetler")
      File.write("#{dir}/ozetler/#{'c' * 64}", "")
      env = {
        "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir, "ETIKET_OKUMA" => reader, "PRODUCTION_UCU" => workflow["env"]["PRODUCTION_UCU"].to_s,
        "GITHUB_OUTPUT" => "#{dir}/out", "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
        "GITHUB_SHA" => "a" * 40, "GITHUB_REF" => "refs/heads/main", "GITHUB_REPOSITORY" => "example/app", "IMAJ" => "ghcr.io/example/app",
        "ETIKETLER" => "ghcr.io/example/app:sha-aaaaaaa\n", "PLATFORMLAR" => "linux/amd64", "SAYI" => "1",
        "KAYNAK_ADRESI" => "https://github.com/example/app", "KAYNAK" => "ghcr.io/example/app:sha-bbbbbbb",
        "DOGRULANAN" => digest, "OZET" => digest, "IMAGE" => "ghcr.io/example/app", "SHA" => "a" * 40,
        "INDEX" => index, "METADATA" => written || metadata, "OLD" => old, "FAILS" => fails.to_s, "ERROR" => error
      }
      log, status = Open3.capture2e(env, "bash", "-c", stubs + script, unsetenv_others: true, chdir: File.join(__dir__, "../.."))
      slept = File.readlines("#{dir}/calls", chomp: true).count("sleep")
      result = File.exist?("#{dir}/out") ? File.read("#{dir}/out") : ""
      output = {"birlestir" => "digest=#{digest}\n", "terfi" => "digest=#{digest}\n", "sandbox" => "ilerledi=true\n"}.fetch(job, "")
      unless status.success? == success && slept == sleeps && log.b.include?(message.b) && result == (success ? output : "")
        abort "#{job} / #{name}: çıkış #{status.exitstatus}, bekleme #{slept} (beklenen #{sleeps})\n#{log}"
      end
    end
  end
end

# Sürüm etiketi: basmadan önce yalnız tam "not found" yok sayılır, başka hata hiçbir etiket basmadan durdurur;
# basılan her etiket aynı biçimde beklenir.
tagging = tag_workflow.fetch("jobs").fetch("etiketle")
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
    # Her imajın ilk FAILS okuması tutmaz.
    local reads="$RUNNER_TEMP/reads-${ref##*/}"; reads=${reads%:*}
    echo read >> "$reads"
    if (( $(wc -l < "$reads") > FAILS )); then printf '%s' "$INDEX"; return; fi
    if [[ $ERROR == eski ]]; then printf '%s' "$OLD"; return; fi
    echo "${ERROR//REF/$ref}" >&2
    return 1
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
}.each { |name, (success, sleeps, extra)| tagged << [name, [0, missing, success, sleeps, ""], extra] }

# 42 sn'lik hak imaj başınadır: üç imajın her biri dört kez eski özet gösterse de iş geçer.
images = "ghcr.io/example/app ghcr.io/example/frame ghcr.io/example/pdf"
tagged << ["üç imaj, her birinde dört kez eski", [4, "eski", true, 12, "example/pdf:v1.2.3"], {"IMAJLAR" => images}]

tagged.each do |name, (fails, error, success, sleeps, message), extra|
  Dir.mktmpdir do |dir|
    File.write("#{dir}/calls", "")
    File.write("#{dir}/tags", "")
    env = {
      "PATH" => ENV.fetch("PATH"), "RUNNER_TEMP" => dir, "ETIKET_OKUMA" => reader,
      "GITHUB_OUTPUT" => "#{dir}/out", "GITHUB_STEP_SUMMARY" => "#{dir}/summary",
      "GITHUB_REPOSITORY" => "example/app", "IMAJLAR" => "ghcr.io/example/app", "ETIKET" => "v1.2.3",
      "AGAC_YEDEGI" => "false", "COMMIT" => "a" * 40,
      "INDEX" => index, "OLD" => old, "FAILS" => fails.to_s, "ERROR" => error,
      "SOURCE_ERROR" => "", "TAG_ERROR" => missing, "EXISTING" => ""
    }.merge(extra)
    log, status = Open3.capture2e(env, "bash", "-c", stubs + script, unsetenv_others: true)
    slept = File.readlines("#{dir}/calls", chomp: true).count("sleep")
    tags = File.readlines("#{dir}/tags", chomp: true).map { |tag| tag.split(":").last }
    output = File.exist?("#{dir}/out") ? File.read("#{dir}/out") : ""
    expected = extra.empty? || success ? %w[v1.2.3 v1.2 v1 latest] * env["IMAJLAR"].split.size : []
    unless status.success? == success && slept == sleeps && log.b.include?(message.b) && tags == expected &&
           output == (success ? "digest=#{digest}\n" : "")
      abort "sürüm etiketi / #{name}: çıkış #{status.exitstatus}, bekleme #{slept} (beklenen #{sleeps}), etiketler #{tags.inspect}\n#{log}"
    end
  end
end
