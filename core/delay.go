package core

import (
	"context"
	"fmt"
	"io"
	"net"
	neturl "net/url"
	"slices"
	"sync/atomic"
	"time"

	"github.com/metacubex/http"
	"github.com/metacubex/mihomo/common/utils"
	"github.com/metacubex/mihomo/component/ca"
	"github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
	"github.com/metacubex/tls"
)

const (
	delayTestConcurrency    = 50
	defaultTestURL          = "https://www.gstatic.com/generate_204"
	defaultDelayTestTimeout = 5 * time.Second
	defaultQualityTestCount = 3
	maxQualityTestCount     = 5
	qualityTestConcurrency  = 4
	maxQualityTestTimeout   = 30 * time.Second
	maxQualityDrainBytes    = 4096
)

var (
	delayTestSlots     = make(slots, delayTestConcurrency)
	qualityTestSlots   = make(slots, qualityTestConcurrency)
	anyDelayTestStatus utils.IntRanges[uint16]

	testURL                 atomic.Pointer[string]
	missingDelayTestProxyAt atomic.Int64

	qualityTestLookupProxy = lookupProxy
	qualityTestTLSConfig   = func() (*tls.Config, error) {
		return ca.GetTLSConfig(ca.Option{})
	}
	qualityTestDial = func(ctx context.Context, proxy constant.Proxy, metadata *constant.Metadata) (net.Conn, error) {
		return proxy.DialContext(ctx, metadata)
	}
)

func setTestURL(url string) {
	if url == "" {
		return
	}
	constant.DefaultTestURL = url
	testURL.Store(&url)
}

func currentTestURL() string {
	if url := testURL.Load(); url != nil && *url != "" {
		return *url
	}
	return defaultTestURL
}

const (
	delayTimedOut int32 = -1
	delayFailed   int32 = -2
)

func delayValue(delay uint16, timedOut bool) int32 {
	switch {
	case delay > 0:
		return int32(delay)
	case timedOut:
		return delayTimedOut
	default:
		return delayFailed
	}
}

// A name the tunnel does not know is what an apply that fell back to the
// default config looks like: every node of the profile fails its test. Say so
// once a second, not once per node, so the log names the real failure.
func reportMissingDelayTestProxy(name string) {
	now := time.Now().UnixNano()
	last := missingDelayTestProxyAt.Load()
	if last != 0 && now-last < int64(time.Second) {
		return
	}
	if !missingDelayTestProxyAt.CompareAndSwap(last, now) {
		return
	}
	logError("delay test: %q is not part of the applied config", name)
}

// A nil answer means the test never got a slot, which says nothing about the proxy.
func handleTestDelay(params *TestDelayParams) *Delay {
	url := params.TestUrl
	if url == "" {
		url = currentTestURL()
	}
	result := &Delay{Name: params.ProxyName, Url: url, Value: delayFailed}

	proxy := lookupProxy(params.ProxyName)
	if proxy == nil {
		reportMissingDelayTestProxy(params.ProxyName)
		return result
	}

	timeout, configured := configuredTestTimeout(proxy.Name(), url)
	if !configured {
		timeout = timeoutFromMillis(params.Timeout, defaultDelayTestTimeout)
	}
	if !delayTestSlots.acquireWithin(context.Background(), timeout) {
		return nil
	}
	defer delayTestSlots.release()

	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	delay, err := proxy.URLTest(ctx, url, anyDelayTestStatus)
	if err != nil {
		delay = 0
	}
	result.Value = delayValue(delay, ctx.Err() != nil)
	return result
}

type testTimeoutProvider interface {
	TestTimeout(url string) (time.Duration, bool)
}

// The longest stands, so no scheduled check passes a node the manual test fails.
func configuredTestTimeout(name, url string) (time.Duration, bool) {
	var longest time.Duration
	for _, pd := range tunnel.ProvidersSnapshot() {
		timed, ok := pd.(testTimeoutProvider)
		if !ok {
			continue
		}
		timeout, ok := timed.TestTimeout(url)
		if !ok || timeout <= longest {
			continue
		}
		if slices.ContainsFunc(pd.Proxies(), func(p constant.Proxy) bool { return p.Name() == name }) {
			longest = timeout
		}
	}
	return longest, longest > 0
}

func clampQualityTimeout(millis int64) time.Duration {
	if millis <= 0 {
		return defaultDelayTestTimeout
	}
	if millis > maxQualityTestTimeout.Milliseconds() {
		return maxQualityTestTimeout
	}
	return timeoutFromMillis(millis, defaultDelayTestTimeout)
}

func handleQualityTest(params *QualityTestParams) (*ProxyQualityResult, error) {
	if params == nil {
		return nil, &MethodError{Code: "invalid_arguments", Message: "missing arguments"}
	}
	count := params.Count
	if count == 0 {
		count = defaultQualityTestCount
	}
	if count < 0 || count > maxQualityTestCount {
		return nil, &MethodError{
			Code:    "invalid_arguments",
			Message: fmt.Sprintf("count must be between 1 and %d", maxQualityTestCount),
		}
	}
	rawURL := params.TestUrl
	if rawURL == "" {
		rawURL = currentTestURL()
	}
	parsed, err := neturl.Parse(rawURL)
	if err != nil || (parsed.Scheme != "http" && parsed.Scheme != "https") || parsed.Host == "" {
		return nil, &MethodError{
			Code:    "invalid_arguments",
			Message: "test-url must be an http or https URL with a host",
		}
	}
	timeout := clampQualityTimeout(params.Timeout)

	result := &ProxyQualityResult{
		Name:       params.ProxyName,
		Url:        rawURL,
		TotalCount: count,
	}
	proxy := qualityTestLookupProxy(params.ProxyName)
	if proxy == nil {
		reportMissingDelayTestProxy(params.ProxyName)
		result.Error = "proxy_not_found"
		return result, nil
	}
	if !qualityTestSlots.acquireWithin(context.Background(), timeout) {
		return nil, &MethodError{Code: "busy", Message: "quality test queue timed out"}
	}
	defer qualityTestSlots.release()

	var tlsConfig *tls.Config
	if parsed.Scheme == "https" {
		tlsConfig, err = qualityTestTLSConfig()
		if err != nil {
			result.Error = probeErrorKind(err)
			return result, nil
		}
	}

	var (
		success int
		sumMs   int64
		firstMs int64
		lastErr string
	)
	for range count {
		elapsedMs, probeErr := probeQualityOnce(rawURL, proxy, tlsConfig, timeout)
		if probeErr != nil {
			lastErr = probeErr.Error()
			continue
		}
		if success == 0 {
			firstMs = elapsedMs
		}
		success++
		sumMs += elapsedMs
	}

	result.SuccessCount = success
	if success > 0 {
		result.FirstHandshakeMs = firstMs
		result.AvgRttMs = (sumMs + int64(success)/2) / int64(success)
	}
	if lastErr != "" {
		result.Error = lastErr
	}
	return result, nil
}

func probeQualityOnce(rawURL string, proxy constant.Proxy, tlsConfig *tls.Config, timeout time.Duration) (int64, error) {
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, rawURL, nil)
	if err != nil {
		return 0, err
	}

	var cfgClone *tls.Config
	if tlsConfig != nil {
		cfgClone = tlsConfig.Clone()
	}
	transport := &http.Transport{
		DisableKeepAlives:   true,
		MaxIdleConns:        -1,
		TLSClientConfig:     cfgClone,
		TLSHandshakeTimeout: timeout,
		DialContext: func(dialCtx context.Context, _, addr string) (net.Conn, error) {
			metadata, err := probeMetadata(addr)
			if err != nil {
				return nil, err
			}
			return qualityTestDial(dialCtx, proxy, metadata)
		},
	}
	defer transport.CloseIdleConnections()

	client := &http.Client{Transport: transport}
	start := time.Now()
	resp, err := client.Do(req)
	if err != nil {
		if ctx.Err() == context.DeadlineExceeded || probeErrorKind(err) == probeErrorTimeout {
			return 0, fmt.Errorf("%s", probeErrorTimeout)
		}
		return 0, err
	}
	elapsedMs := max(time.Since(start).Milliseconds(), 1)
	_, drainErr := io.Copy(io.Discard, io.LimitReader(resp.Body, maxQualityDrainBytes))
	_ = resp.Body.Close()
	if drainErr != nil {
		if ctx.Err() == context.DeadlineExceeded || probeErrorKind(drainErr) == probeErrorTimeout {
			return 0, fmt.Errorf("%s", probeErrorTimeout)
		}
		return 0, drainErr
	}

	if resp.StatusCode < http.StatusOK || resp.StatusCode >= http.StatusBadRequest {
		return 0, fmt.Errorf("http_%d", resp.StatusCode)
	}
	return elapsedMs, nil
}
