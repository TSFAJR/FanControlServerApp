package main

import "testing"

func TestListenAddrUsesConfiguredBind(t *testing.T) {
	t.Setenv("external_access", "true")
	t.Setenv("service_bind", "192.168.8.128")
	t.Setenv("service_port", "19527")
	if got := listenAddr(); got != "192.168.8.128:19527" {
		t.Fatalf("listenAddr() = %q", got)
	}
}

func TestListenAddrRejectsInvalidBind(t *testing.T) {
	t.Setenv("external_access", "")
	t.Setenv("service_bind", "not-an-ip")
	t.Setenv("service_port", "19527")
	if got := listenAddr(); got != "127.0.0.1:19527" {
		t.Fatalf("listenAddr() = %q", got)
	}
}
