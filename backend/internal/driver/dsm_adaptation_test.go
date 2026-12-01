package driver

import "testing"

func TestAllowedFanWhitelist(t *testing.T) {
	t.Setenv("FANCONTROL_ALLOWED_CHIP", "it8772")
	t.Setenv("FANCONTROL_ALLOWED_PWM_INDEX", "3")

	if !allowedFan("it8772", "3") {
		t.Fatal("expected it8772 pwm3 to be allowed")
	}
	if allowedFan("it8772", "2") {
		t.Fatal("expected pwm2 to be rejected")
	}
	if allowedFan("coretemp", "3") {
		t.Fatal("expected other chips to be rejected")
	}
}

func TestCommandPathFromEnvironment(t *testing.T) {
	t.Setenv("SMARTCTL_PATH", "/bin/smartctl")
	if got := commandPath("SMARTCTL_PATH", "smartctl"); got != "/bin/smartctl" {
		t.Fatalf("commandPath() = %q", got)
	}
}

func TestDSMTemperatureFallbackParsers(t *testing.T) {
	nvme := parseSingleTemperature(reNVMeCLITemp, []byte("temperature : 44 C\n"))
	if nvme == nil || *nvme != 44 {
		t.Fatalf("NVMe temperature = %v", nvme)
	}
	sata := parseSingleTemperature(reSynodiskTemp, []byte("disk /dev/sda temp is 39\n"))
	if sata == nil || *sata != 39 {
		t.Fatalf("synodisk temperature = %v", sata)
	}
}
