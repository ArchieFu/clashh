// fd_waiter.go：socket 保护等待表（纯内存逻辑，可在宿主机单测）。
package main

import (
	"sync"
	"time"
)

// fdWaiterRegistry：把 socket hook 产生的 fd 交给 App 保护。
// hook 触发后登记等待，App 回调 setFdMap(id) 时唤醒；超时后放弃等待并记录告警。
type fdWaiterRegistry struct {
	mu      sync.Mutex
	waiters map[int64]chan struct{}
}

func newFdWaiterRegistry() *fdWaiterRegistry {
	return &fdWaiterRegistry{waiters: make(map[int64]chan struct{})}
}

// WaitChan：为 id 登记一个等待通道；重复登记返回同一个通道。
func (r *fdWaiterRegistry) WaitChan(id int64) chan struct{} {
	r.mu.Lock()
	defer r.mu.Unlock()
	if ch, ok := r.waiters[id]; ok {
		return ch
	}
	ch := make(chan struct{}, 1)
	r.waiters[id] = ch
	return ch
}

// Notify：App 确认已保护该 fd 后唤醒等待方；返回是否命中等待项。
func (r *fdWaiterRegistry) Notify(id int64) bool {
	r.mu.Lock()
	ch, ok := r.waiters[id]
	if ok {
		delete(r.waiters, id)
	}
	r.mu.Unlock()
	if ok {
		select {
		case ch <- struct{}{}:
		default:
		}
	}
	return ok
}

// Drop：清理等待项（超时/提前结束时调用）。
func (r *fdWaiterRegistry) Drop(id int64) {
	r.mu.Lock()
	delete(r.waiters, id)
	r.mu.Unlock()
}

// Wait：最多等待 timeout；返回是否在超时前被 Notify。
func (r *fdWaiterRegistry) Wait(ch chan struct{}, timeout time.Duration) bool {
	timer := time.NewTimer(timeout)
	defer timer.Stop()
	select {
	case <-ch:
		return true
	case <-timer.C:
		return false
	}
}
