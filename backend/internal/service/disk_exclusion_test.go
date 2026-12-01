package service

import (
	"reflect"
	"testing"

	"fancontrolserver/internal/model"
)

func diskTemp(v float64) *float64 { return &v }

func TestDiskIsExcludedMatchesSerialAndFallbackName(t *testing.T) {
	disk := model.DiskInfo{Name: "sda", Serial: "SERIAL-01"}
	if !diskIsExcluded(disk, []string{"SERIAL-01"}) {
		t.Fatal("expected serial number to match")
	}
	if !diskIsExcluded(disk, []string{"sda"}) {
		t.Fatal("expected legacy device name to match")
	}
	if diskIsExcluded(disk, []string{"SERIAL-02"}) {
		t.Fatal("unexpected match")
	}
}

func TestResolveAggregateDiskSourcesIgnoreExcludedDisks(t *testing.T) {
	controller := &Controller{}
	disks := model.DiskPayload{
		AvgTemp: diskTemp(40),
		Details: []model.DiskInfo{
			{Name: "sda", Serial: "A", Temp: diskTemp(40), Status: model.DiskStatusActive},
			{Name: "sdb", Serial: "B", Temp: diskTemp(60), Status: model.DiskStatusActive, Excluded: true},
		},
	}

	if got := controller.resolveSourceTemp("disk_max", nil, nil, disks, nil); got == nil || *got != 40 {
		t.Fatalf("disk_max = %v, want 40", got)
	}
	if got := controller.resolveSourceTemp("max", nil, nil, disks, nil); got == nil || *got != 40 {
		t.Fatalf("max = %v, want 40", got)
	}
	// 显式选择某块盘时不受聚合排除设置影响。
	if got := controller.resolveSourceTemp("disk:B", nil, nil, disks, nil); got == nil || *got != 60 {
		t.Fatalf("disk:B = %v, want 60", got)
	}
}

func TestNormalizeConfigCleansDiskExcluded(t *testing.T) {
	cfg := model.Config{
		Version: model.CurrentConfigVersion,
		Global: model.GlobalConfig{
			UpdateIntervalMS: 2000,
			EmergencyTemp:    50,
			StopBehavior:     model.StopBehaviorSet,
			DiskExcluded:     []string{" B ", "", "A", "B"},
		},
	}
	normalizeConfig(&cfg)
	if want := []string{"A", "B"}; !reflect.DeepEqual(cfg.Global.DiskExcluded, want) {
		t.Fatalf("DiskExcluded = %#v, want %#v", cfg.Global.DiskExcluded, want)
	}
}
