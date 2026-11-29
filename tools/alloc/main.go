package main

import (
	"fmt"
	"os"
	"runtime"
	"strconv"
	"strings"
)

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, "usage: alloc <MiB>")
		os.Exit(2)
	}
	mb, err := strconv.Atoi(os.Args[1])
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(2)
	}
	buf := make([]byte, mb<<20)
	for i := range buf {
		buf[i] = byte(i)
	}
	status, _ := os.ReadFile("/proc/self/status")
	fmt.Printf("touched %d MiB and still running\n", mb)
	for _, line := range strings.Split(string(status), "\n") {
		if strings.HasPrefix(line, "VmHWM:") || strings.HasPrefix(line, "VmRSS:") {
			fmt.Println(line)
		}
	}
	runtime.KeepAlive(buf)
}
