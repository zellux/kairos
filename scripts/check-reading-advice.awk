# Validate selected ARM boot/font VMA access advice in a private smaps snapshot.
# awk -v expected_boot=0 -v expected_fonts=0 -f check-reading-advice.awk SMAPS
# For non-target processes, allow_missing=1 permits an absent family only off.
function finish() {
    if (kind == "") return
    if (!flags_seen) invalid = 1
    maps[kind]++
    random_maps[kind] += random_flag
}
BEGIN {
    if (expected_boot !~ /^[01]$/ || expected_fonts !~ /^[01]$/) {
        setup_invalid = 1
        exit 1
    }
}
/^[0-9a-f]+-[0-9a-f]+ / {
    finish()
    kind = ""; flags_seen = 0; random_flag = 0
    path = $NF
    if ($5 + 0 <= 0 || index(path, "..")) next
    if ($2 ~ /^r..p$/ &&
            (path == "/system/framework/arm/boot.oat" ||
             path ~ /^\/system\/framework\/arm\/boot-[A-Za-z0-9_.-]+[.]oat$/)) kind = "boot_oat"
    if (($2 == "r--p" || $2 == "r--s") &&
            path ~ /^\/system\/fonts\/[A-Za-z0-9_-][A-Za-z0-9_.-]*[.](ttf|ttc|otf)$/) kind = "system_fonts"
    next
}
$1 == "VmFlags:" && kind != "" {
    if (flags_seen) invalid = 1
    flags_seen = 1
    for (i = 2; i <= NF; i++) if ($i == "rr") random_flag = 1
}
END {
    if (setup_invalid) exit 1
    finish()
    print "category\tmaps\trandom_maps\texpected_random\tvalid"
    for (j = 1; j <= 2; j++) {
        category = j == 1 ? "boot_oat" : "system_fonts"
        expected = j == 1 ? expected_boot : expected_fonts
        count = maps[category] + 0
        advised = random_maps[category] + 0
        valid = !invalid && (count > 0 || (allow_missing == 1 && expected == 0)) &&
                (expected == 0 ? advised == 0 : count > 0 && advised == count)
        printf "%s\t%d\t%d\t%d\t%d\n", category, count, advised, expected, valid
        if (!valid) failed = 1
    }
    exit failed ? 1 : 0
}
