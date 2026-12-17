package platform

import (
	"errors"
	"fmt"
	"runtime"
	"sync"
	"syscall"
	"time"
	"unsafe"
)

// A small part of COM, the way Windows offers audio and media. No C compiler is needed.

// object is a COM object: a pointer to a table of functions.
type object struct{ table *[32]uintptr }

type hresult uint32

func (h hresult) Error() string { return fmt.Sprintf("Windows error 0x%08X", uint32(h)) }

// call runs function number n of the object.
//
//go:uintptrescapes
func (o *object) call(n int, args ...uintptr) error {
	all := append([]uintptr{uintptr(unsafe.Pointer(o))}, args...)
	r, _, _ := syscall.SyscallN(o.table[n], all...)
	runtime.KeepAlive(o)
	if int32(r) < 0 {
		return hresult(r)
	}
	return nil
}

// get runs a function that gives back another object.
func (o *object) get(n int) (*object, error) {
	var out *object
	if err := o.call(n, uintptr(unsafe.Pointer(&out))); err != nil {
		return nil, err
	}
	return out, nil // nil when there is none, which is not an error
}

func (o *object) as(id *syscall.GUID) (*object, error) {
	var out *object
	err := o.call(0, uintptr(unsafe.Pointer(id)), uintptr(unsafe.Pointer(&out)))
	return out, err
}

func (o *object) release() {
	if o != nil {
		syscall.SyscallN(o.table[2], uintptr(unsafe.Pointer(o)))
	}
}

func guid(a uint32, b, c uint16, d ...byte) *syscall.GUID {
	return &syscall.GUID{Data1: a, Data2: b, Data3: c, Data4: [8]byte(d)}
}

// thread runs COM work on one thread that stays set up for it.
type thread struct {
	once sync.Once
	jobs chan func()
}

var errSlow = errors.New("Windows did not answer in time")

func (t *thread) do(f func() error) error {
	t.once.Do(func() {
		t.jobs = make(chan func())
		go func() {
			runtime.LockOSThread()
			coInitializeEx.Call(0, 0) // 0 is "multithreaded". It stays set up until the program ends.
			for job := range t.jobs {
				job()
			}
		}()
	})
	done := make(chan error, 1)
	limit := time.After(3 * time.Second)
	select {
	case t.jobs <- func() { done <- f() }:
	case <-limit:
		return errSlow
	}
	select {
	case err := <-done:
		return err
	case <-limit:
		return errSlow
	}
}
