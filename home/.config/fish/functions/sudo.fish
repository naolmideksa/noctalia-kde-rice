function sudo
    if test "$argv[1]" = code
        code $argv[2..]
    else
        command sudo $argv
    end
end
