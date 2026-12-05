nezha_proxy_on() {
    _proxy="${1:-http://127.0.0.1:8080}"
    export ALL_PROXY="$_proxy"
    export HTTP_PROXY="$_proxy"
    export HTTPS_PROXY="$_proxy"
    export NO_PROXY="localhost,127.0.0.1,::1"
    export http_proxy="$_proxy"
    export https_proxy="$_proxy"
    export no_proxy="localhost,127.0.0.1,::1"
    printf 'proxy on: %s\n' "$_proxy"
}

nezha_proxy_off() {
    unset ALL_PROXY HTTP_PROXY HTTPS_PROXY NO_PROXY
    unset http_proxy https_proxy no_proxy
    printf 'proxy off\n'
}

nezha_proxy_status() {
    env | grep -i '_proxy=' | sort
}
