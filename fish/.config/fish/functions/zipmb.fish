function zipmb
    unzip -l $argv | awk '$1 ~ /^[0-9]+$/ { sub(/^ *[0-9]+/, sprintf("%10.2f MB", $1/1048576)) } 1'
end
