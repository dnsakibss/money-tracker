// Compiles a dart2wasm-generated main module from `source` which can then
// be instantiated via the `instantiate` method.
//
// `source` needs to be a `Response` object (or promise thereof) e.g. created
// via the `fetch()` JS API.
export async function compileStreaming(source) {
  const builtins = {builtins: ['js-string'], importedStringConstants: ''};
  return new CompiledApp(
      await _compileStreaming(source, builtins), builtins);
}

// Compiles a dart2wasm-generated wasm module from `bytes` which is then
// instantiable via the `instantiate` method.
export async function compile(bytes) {
  const builtins = {builtins: ['js-string'], importedStringConstants: ''};
  return new CompiledApp(await WebAssembly.compile(bytes, builtins), builtins);
}

let _isCompileStreamingSupported;
async function _compileStreaming(source, builtins) {
  _isCompileStreamingSupported ??= WebAssembly.compileStreaming(
    new Response(
      new Uint8Array([0,97,115,109,1,0,0,0,1,4,1,96,0,0,2,23,1,14,119,97,115,109,58,106,115,45,115,116,114,105,110,103,4,99,97,115,116,0,0]),
      {headers: {'Content-Type': 'application/wasm'}},
    ),
    builtins,
  ).then(() => false, (e) => e instanceof WebAssembly.CompileError);
  if (await _isCompileStreamingSupported) {
    return WebAssembly.compileStreaming(source, builtins);
  }
  return WebAssembly.compile(await (await source).arrayBuffer(), builtins);
}

class CompiledApp {
  constructor(module, builtins) {
    this.module = module;
    this.builtins = builtins;
  }

  // The second argument is an options object containing:
  // `loadDeferredModules` is a JS function that takes an array of module names
  //   matching wasm files produced by the dart2wasm compiler. It also takes a
  //   callback that should be invoked for each loaded module with 2 arguments:
  //   (1) the module name, (2) the loaded module in a format supported by
  //   `WebAssembly.compile` or `WebAssembly.compileStreaming`. The callback
  //   returns a Promise that resolves when the module is instantiated.
  //   loadDeferredModules should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  // `loadDeferredId` is a JS function that takes load ID produced by the
  //   compiler when the `use-load-ids` option is passed. Each load ID maps to
  //   one or more wasm files as specified in the emitted JSON file. It also
  //   takes a callback that should be invoked for each loaded module with 2
  //   arguments: (1) the module name, (2) the loaded module in a format
  //   supported by `WebAssembly.compile` or `WebAssembly.compileStreaming`.
  //   The callback returns a Promise that resolves when the module is
  //   instantiated.
  //   loadDeferredId should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  async instantiate(additionalImports, {loadDeferredModules, loadDeferredId} = {}) {
    let dartInstance;

    // Prints to the console
    function printToConsole(value) {
      if (typeof dartPrint == "function") {
        dartPrint(value);
        return;
      }
      if (typeof console == "object" && typeof console.log != "undefined") {
        console.log(value);
        return;
      }
      if (typeof print == "function") {
        print(value);
        return;
      }

      throw "Unable to print message: " + value;
    }

    // A special symbol attached to functions that wrap Dart functions.
    const jsWrappedDartFunctionSymbol = Symbol("JSWrappedDartFunction");

    function finalizeWrapper(dartFunction, wrapped) {
      wrapped.dartFunction = dartFunction;
      wrapped[jsWrappedDartFunctionSymbol] = true;
      return wrapped;
    }

    // Imports
    const dart2wasm = {
            AB: x0 => new Uint8Array(x0),
      AC: (o, start, length) => new Uint16Array(o.buffer, o.byteOffset + start, length),
      AD: x0 => x0.height,
      AE: x0 => x0.computedStyleMap(),
      AF: x0 => x0.clientX,
      AG: (x0,x1) => x0.requestAnimationFrame(x1),
      AH: x0 => x0.pathname,
      AI: x0 => x0.orientation,
      AJ: (o, a) => o == a,
      AK: x0 => globalThis.Number.isSafeInteger(x0),
      AL: (x0,x1,x2) => x0.getDirectoryHandle(x1,x2),
      AM: (x0,x1) => x0.getInt32(x1),
      AN: x0 => ({files: x0}),
      AO: (o) => {
        const typeofValue = typeof o;
        return (typeofValue === 'object') ||
            typeofValue === 'function';
      },
      AP: (x0,x1,x2) => x0.removeEventListener(x1,x2),
      B: s => printToConsole(s),
      BB: x0 => new Uint8ClampedArray(x0),
      BC: (o, start, length) => new Int16Array(o.buffer, o.byteOffset + start, length),
      BD: x0 => x0.width,
      BE: (x0,x1) => x0.get(x1),
      BF: x0 => x0.changedTouches,
      BG: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      BH: (x0,x1,x2,x3) => x0.replaceState(x1,x2,x3),
      BI: (x0,x1) => x0.querySelector(x1),
      BJ: (o, t) => typeof o === t,
      BK: (o, a) => o % a,
      BL: (x0,x1) => new URL(x0,x1),
      BM: (x0,x1) => x0.read(x1),
      BN: (x0,x1) => x0.canShare(x1),
      BO: x0 => x0.serviceWorker,
      BP: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      C: Function.prototype.call.bind(Number.prototype.toString),
      CB: x0 => new Int16Array(x0),
      CC: (o, start, length) => new Uint8ClampedArray(o.buffer, o.byteOffset + start, length),
      CD: x0 => x0.screen,
      CE: (o, p) => p in o,
      CF: x0 => x0.key,
      CG: x0 => x0.now(),
      CH: o => {
        const proto = Object.getPrototypeOf(o);
        return proto === Object.prototype || proto === null;
      },
      CI: (x0,x1) => { x0.title = x1 },
      CJ: x0 => x0.r,
      CK: (o, a) => o / a,
      CL: x0 => x0.pathname,
      CM: (x0,x1,x2) => x0.read(x1,x2),
      CN: (x0,x1) => x0.share(x1),
      CO: (x0,x1,x2) => x0.setAttribute(x1,x2),
      CP: x0 => x0.length,
      D: Function.prototype.call.bind(BigInt.prototype.toString),
      DB: x0 => new Uint16Array(x0),
      DC: (o, start, length) => new Uint8Array(o.buffer, o.byteOffset + start, length),
      DD: o => {
        if (o === null || o === undefined) return 0;
        if (typeof(o) === 'string') return 1;
        return 2;
      },
      DE: (x0,x1) => { x0.textContent = x1 },
      DF: x0 => x0.identifier,
      DG: x0 => x0.performance,
      DH: o => Object.keys(o),
      DI: (x0,x1) => x0.vibrate(x1),
      DJ: x0 => x0.c,
      DK: (x0,x1,x2) => x0.sqlite3_column_int64(x1,x2),
      DL: x0 => x0.getDirectory(),
      DM: () => globalThis.WebAssembly,
      DN: () => new FileReader(),
      DO: x0 => x0.documentElement,
      DP: (x0,x1) => x0.item(x1),
      E: (exn) => {
        let stackString = exn.toString();
        let frames = stackString.split('\n');
        let drop = 4;
        if (frames[0].startsWith('Error')) {
            drop += 1;
        }
        return frames.slice(drop).join('\n');
      },
      EB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI16ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      EC: (o, start, length) => new Int8Array(o.buffer, o.byteOffset + start, length),
      ED: x0 => x0.tabIndex,
      EE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      EF: x0 => x0.touches,
      EG: x0 => new Uint8Array(x0),
      EH: x0 => x0.state,
      EI: x0 => x0.content,
      EJ: x0 => x0.p,
      EK: (x0,x1,x2) => x0.sqlite3_column_type(x1,x2),
      EL: () => globalThis.navigator,
      EM: x0 => x0.href,
      EN: (x0,x1) => x0.readAsArrayBuffer(x1),
      EO: (x0,x1,x2) => x0.insertBefore(x1,x2),
      EP: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      F: () => new Error().stack,
      FB: x0 => new Int32Array(x0),
      FC: (x0,x1) => x0.querySelector(x1),
      FD: (x0,x1) => x0.contains(x1),
      FE: x0 => x0.matches,
      FF: x0 => x0.pressure,
      FG: (x0,x1,x2) => x0.slice(x1,x2),
      FH: x0 => x0.hash,
      FI: x0 => x0.document,
      FJ: x0 => x0.i,
      FK: (x0,x1) => x0.sqlite3_column_count(x1),
      FL: (x0,x1) => globalThis.fetch(x0,x1),
      FM: (x0,x1) => x0.openCursor(x1),
      FN: x0 => x0.result,
      FO: x0 => x0.id,
      FP: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      G: s => JSON.stringify(s),
      GB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      GC: (x0,x1) => x0.item(x1),
      GD: x0 => x0.activeElement,
      GE: (x0,x1) => x0.matchMedia(x1),
      GF: x0 => x0.tiltY,
      GG: (x0,x1) => x0.decode(x1),
      GH: x0 => x0.state,
      GI: (x0,x1) => x0.getRandomValues(x1),
      GJ: x0 => x0.port1,
      GK: (x0,x1,x2,x3,x4,x5,x6) => x0.dart_sqlite3_create_function_v2(x1,x2,x3,x4,x5,x6),
      GL: (x0,x1) => x0.sqlite3session_delete(x1),
      GM: x0 => x0.arrayBuffer(),
      GN: () => new XMLHttpRequest(),
      GO: x0 => x0.offsetHeight,
      GP: x0 => globalThis.URL.createObjectURL(x0),
      H: Function.prototype.call.bind(Number.prototype.toString),
      HB: x0 => new Uint32Array(x0),
      HC: x0 => x0.length,
      HD: x0 => x0.parentNode,
      HE: x0 => x0.matches,
      HF: x0 => x0.tiltX,
      HG: (x0,x1) => x0.adoptText(x1),
      HH: (x0,x1) => x0.go(x1),
      HI: () => globalThis.crypto,
      HJ: (x0,x1,x2) => x0.transaction(x1,x2),
      HK: (x0,x1,x2,x3) => x0.sqlite3_result_error(x1,x2,x3),
      HL: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      HM: () => globalThis.Blob,
      HN: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      HO: x0 => x0.offsetWidth,
      HP: x0 => x0.name,
      I: Function.prototype.call.bind(String.prototype.indexOf),
      IB: x0 => new Float32Array(x0),
      IC: (x0,x1) => x0.querySelectorAll(x1),
      ID: x0 => x0.tagName,
      IE: o => typeof o === 'function' && o[jsWrappedDartFunctionSymbol] === true,
      IF: x0 => x0.pointerType,
      IG: x0 => x0.first(),
      IH: (x0,x1) => x0.querySelectorAll(x1),
      II: l => new DataView(new ArrayBuffer(l)),
      IJ: x0 => x0.close(),
      IK: (x0,x1,x2) => x0.sqlite3_result_subtype(x1,x2),
      IL: (x0,x1) => x0.unregister(x1),
      IM: x0 => x0.value,
      IN: x0 => x0.send(),
      IO: x0 => x0.stopPropagation(),
      IP: x0 => x0.size,
      J: (s, p, i) => s.lastIndexOf(p, i),
      JB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      JC: (x0,x1) => x0.getAttribute(x1),
      JD: x0 => x0.target,
      JE: f => f.dartFunction,
      JF: x0 => x0.pointerId,
      JG: x0 => x0.next(),
      JH: (x0,x1) => x0.removeProperty(x1),
      JI: (a, i) => a.splice(i, 1),
      JJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      JK: (x0,x1,x2,x3,x4) => x0.sqlite3_result_blob64(x1,x2,x3,x4),
      JL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      JM: x0 => x0.key,
      JN: x0 => x0.type,
      JO: x0 => x0.disabled,
      JP: x0 => x0.files,
      K: (exn) => {
        if (exn instanceof Error) {
          return exn.stack;
        } else {
          return null;
        }
      },
      KB: x0 => new Float64Array(x0),
      KC: x0 => x0.remove(),
      KD: x0 => x0.clientY,
      KE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      KF: x0 => x0.getCoalescedEvents(),
      KG: x0 => x0.current(),
      KH: (x0,x1) => x0.add(x1),
      KI: a => a.pop(),
      KJ: x0 => x0.commit(),
      KK: (x0,x1,x2,x3,x4) => x0.sqlite3_result_text(x1,x2,x3,x4),
      KL: x0 => new FinalizationRegistry(x0),
      KM: x0 => x0.continue(),
      KN: x0 => x0.response,
      KO: (x0,x1) => { x0.min = x1 },
      KP: x0 => x0.target,
      L: o => o === undefined,
      LB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF64ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      LC: (x0,x1) => x0.appendChild(x1),
      LD: x0 => x0.clientX,
      LE: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      LF: s => s.trimLeft(),
      LG: (x0,x1) => new Intl.v8BreakIterator(x0,x1),
      LH: x0 => x0.data,
      LI: x0 => new WeakRef(x0),
      LJ: x0 => x0.abort(),
      LK: (x0,x1,x2) => x0.sqlite3_result_double(x1,x2),
      LL: () => globalThis.FinalizationRegistry,
      LM: x0 => x0.error,
      LN: (x0,x1) => { x0.responseType = x1 },
      LO: (x0,x1) => { x0.max = x1 },
      LP: (x0,x1) => { x0.display = x1 },
      M: o => String(o),
      MB: x0 => new ArrayBuffer(x0),
      MC: (x0,x1) => x0.append(x1),
      MD: (x0,x1,x2) => x0.addEventListener(x1,x2),
      ME: (p, s, f) => p.then(s, (e) => f(e, e === undefined)),
      MF: (x0,x1) => x0[x1],
      MG: x0 => x0.v8BreakIterator,
      MH: (x0,x1) => x0.removeAttribute(x1),
      MI: x0 => x0.deref(),
      MJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      MK: (x0,x1,x2) => x0.sqlite3_result_int64(x1,x2),
      ML: x0 => x0.exports,
      MM: x0 => x0.result,
      MN: x0 => x0.vendor,
      MO: (x0,x1) => { x0.disabled = x1 },
      MP: x0 => x0.style,
      N: () => globalThis.Promise.resolve(),
      NB: (x0,x1,x2) => new Uint8Array(x0,x1,x2),
      NC: (x0,x1,x2,x3) => x0.setProperty(x1,x2,x3),
      ND: (x0,x1,x2) => x0.setAttribute(x1,x2),
      NE: (o, i) => o[i],
      NF: x0 => x0.index,
      NG: () => globalThis.Intl,
      NH: (x0,x1) => { x0.value = x1 },
      NI: () => globalThis.WeakRef,
      NJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      NK: (x0,x1) => x0.sqlite3_result_null(x1),
      NL: x0 => x0.call(),
      NM: (x0,x1) => globalThis.IDBKeyRange.bound(x0,x1),
      NN: x0 => new Blob(x0),
      NO: (x0,x1) => { x0.scrollLeft = x1 },
      NP: (x0,x1) => { x0.accept = x1 },
      O: (x0,x1) => x0.then(x1),
      OB: (x0,x1,x2) => new DataView(x0,x1,x2),
      OC: x0 => x0.style,
      OD: (x0,x1) => x0.closest(x1),
      OE: o => o.length,
      OF: s => s.toUpperCase(),
      OG: (x0,x1) => x0.segment(x1),
      OH: (x0,x1) => { x0.value = x1 },
      OI: (o, offsetInBytes, lengthInBytes) => {
        var dst = new ArrayBuffer(lengthInBytes);
        new Uint8Array(dst).set(new Uint8Array(o, offsetInBytes, lengthInBytes));
        return new DataView(dst);
      },
      OJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      OK: (x0,x1) => x0.sqlite3_value_blob(x1),
      OL: x0 => x0.instance,
      OM: x0 => x0.length,
      ON: x0 => globalThis.fetch(x0),
      OO: (x0,x1) => { x0.spellcheck = x1 },
      OP: (x0,x1) => { x0.multiple = x1 },
      P: (c) =>
      queueMicrotask(() => dartInstance.exports.$invokeCallback(c)),
      PB: (o, p) => o[p],
      PC: x0 => x0.debugShowSemanticsNodes,
      PD: (ms, c) =>
      setTimeout(() => dartInstance.exports.$invokeCallback(c),ms),
      PE: o => {
        if (o === undefined) return 1;
        var type = typeof o;
        if (type === 'boolean') return 2;
        if (type === 'number') return 3;
        if (type === 'string') return 4;
        if (o instanceof Array) return 5;
        if (ArrayBuffer.isView(o)) {
          if (o instanceof Int8Array) return 6;
          if (o instanceof Uint8Array) return 7;
          if (o instanceof Uint8ClampedArray) return 8;
          if (o instanceof Int16Array) return 9;
          if (o instanceof Uint16Array) return 10;
          if (o instanceof Int32Array) return 11;
          if (o instanceof Uint32Array) return 12;
          if (o instanceof Float32Array) return 13;
          if (o instanceof Float64Array) return 14;
          if (o instanceof DataView) return 15;
        }
        if (o instanceof ArrayBuffer) return 16;
        // Feature check for `SharedArrayBuffer` before doing a type-check.
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
            return 17;
        }
        if (o instanceof Promise) return 18;
        return 19;
      },
      PF: x0 => x0.pop(),
      PG: x0 => x0.index,
      PH: x0 => x0.value,
      PI: (a, s, e) => a.slice(s, e),
      PJ: (x0,x1) => { x0.onerror = x1 },
      PK: (x0,x1) => x0.sqlite3_value_bytes(x1),
      PL: (x0,x1,x2) => x0.instantiateStreaming(x1,x2),
      PM: (x0,x1) => x0.get(x1),
      PN: x0 => x0.arrayBuffer(),
      PO: (x0,x1) => { x0.disabled = x1 },
      PP: (x0,x1) => { x0.draggable = x1 },
      Q: (x0,x1) => x0.didCreateEngineInitializer(x1),
      QB: (o) => new DataView(o.buffer, o.byteOffset, o.byteLength),
      QC: o => o,
      QD: (handle) => clearTimeout(handle),
      QE: x0 => x0.language,
      QF: x0 => x0.flags,
      QG: x0 => x0.next(),
      QH: x0 => x0.selectionDirection,
      QI: () => new MessageChannel(),
      QJ: x0 => new DOMException(x0),
      QK: (x0,x1) => x0.sqlite3_value_text(x1),
      QL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      QM: (x0,x1) => x0.index(x1),
      QN: (x0,x1,x2,x3,x4,x5) => ({method: x0,headers: x1,body: x2,credentials: x3,redirect: x4,signal: x5}),
      QO: (x0,x1,x2,x3,x4,x5,x6,x7,x8,x9) => x0.drawImage(x1,x2,x3,x4,x5,x6,x7,x8,x9),
      QP: (x0,x1) => { x0.type = x1 },
      R: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      RB: Function.prototype.call.bind(Object.getOwnPropertyDescriptor(DataView.prototype, 'byteLength').get),
      RC: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'boolean') return 1;
        return 2;
      },
      RD: x0 => x0.maxTouchPoints,
      RE: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      RF: (a, s) => a.join(s),
      RG: x0 => x0.value,
      RH: x0 => x0.selectionStart,
      RI: x0 => new BroadcastChannel(x0),
      RJ: x0 => x0.error,
      RK: (x0,x1) => x0.sqlite3_value_double(x1),
      RL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      RM: x0 => x0.openKeyCursor(),
      RN: (x0,x1) => globalThis.fetch(x0,x1),
      RO: (x0,x1) => x0.getContext(x1),
      RP: x0 => ({type: x0}),
      S: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      SB: o => o.byteOffset,
      SC: (x0,x1) => x0.warn(x1),
      SD: x0 => x0.platform,
      SE: () => globalThis.window.FinalizationRegistry,
      SF: (x0,x1) => x0.error(x1),
      SG: x0 => x0.done,
      SH: x0 => x0.selectionEnd,
      SI: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      SJ: (x0,x1) => { x0.onabort = x1 },
      SK: (x0,x1) => x0.sqlite3_value_int64(x1),
      SL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      SM: x0 => x0.primaryKey,
      SN: (x0,x1) => x0.get(x1),
      SO: (x0,x1) => { x0.height = x1 },
      SP: (x0,x1) => new Blob(x0,x1),
      T: (x0,x1) => ({initializeEngine: x0,autoStart: x1}),
      TB: o => o.buffer,
      TC: x0 => x0.console,
      TD: s => new Date(s * 1000).getTimezoneOffset() * 60,
      TE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      TF: () => globalThis.console,
      TG: (o, m, a) => o[m].apply(o, a),
      TH: x0 => x0.value,
      TI: (x0,x1,x2,x3) => x0.removeEventListener(x1,x2,x3),
      TJ: (x0,x1) => { x0.oncomplete = x1 },
      TK: (x0,x1) => x0.sqlite3_value_type(x1),
      TL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      TM: (x0,x1,x2) => x0.open(x1,x2),
      TN: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      TO: (x0,x1) => { x0.width = x1 },
      TP: x0 => globalThis.URL.revokeObjectURL(x0),
      U: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      UB: Function.prototype.call.bind(DataView.prototype.getUint8),
      UC: () => globalThis.window,
      UD: Date.now,
      UE: x0 => new window.FinalizationRegistry(x0),
      UF: s => s.trimRight(),
      UG: x0 => x0.iterator,
      UH: x0 => x0.selectionDirection,
      UI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      UJ: (x0,x1) => x0.objectStore(x1),
      UK: (x0,x1,x2) => x0.sqlite3_extended_result_codes(x1,x2),
      UL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      UM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      UN: (x0,x1) => x0.forEach(x1),
      UO: (x0,x1) => x0.transferFromImageBitmap(x1),
      UP: (x0,x1) => { x0.download = x1 },
      V: x0 => new Promise(x0),
      VB: (b, o) => new DataView(b, o),
      VC: (o, c) => o instanceof c,
      VD: (x0,x1) => x0.contains(x1),
      VE: (x0,x1) => x0.unregister(x1),
      VF: x0 => x0.blur(),
      VG: () => globalThis.Symbol,
      VH: x0 => x0.selectionStart,
      VI: x0 => globalThis.Array.isArray(x0),
      VJ: (x0,x1) => x0.sqlite3_get_autocommit(x1),
      VK: (x0,x1,x2,x3,x4) => x0.sqlite3_open_v2(x1,x2,x3,x4),
      VL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      VM: (x0,x1) => { x0.onupgradeneeded = x1 },
      VN: x0 => x0.statusText,
      VO: x0 => x0.height,
      VP: (x0,x1) => { x0.target = x1 },
      W: (x0,x1,x2) => x0.call(x1,x2),
      WB: (b, o, l) => new DataView(b, o, l),
      WC: (x0,x1) => x0.exec(x1),
      WD: (decoder, codeUnits) => decoder.decode(codeUnits),
      WE: x0 => x0.preventDefault(),
      WF: x0 => x0.button,
      WG: (x0,x1) => new Intl.Segmenter(x0,x1),
      WH: x0 => x0.selectionEnd,
      WI: x0 => x0.table,
      WJ: (x0,x1) => x0.sqlite3_finalize(x1),
      WK: x0 => x0.sqlite3_initialize(),
      WL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      WM: x0 => ({autoIncrement: x0}),
      WN: x0 => x0.url,
      WO: x0 => x0.width,
      WP: (x0,x1) => { x0.href = x1 },
      X: (constructor, args) => {
        const factoryFunction = constructor.bind.apply(
            constructor, [null, ...args]);
        return new factoryFunction();
      },
      XB: Function.prototype.call.bind(DataView.prototype.getFloat64),
      XC: x0 => x0.length,
      XD: () => new TextDecoder("utf-8", {fatal: true}),
      XE: x0 => x0.parent,
      XF: (x0,x1) => x0.prepend(x1),
      XG: x0 => x0.Segmenter,
      XH: (x0,x1) => { x0.name = x1 },
      XI: x0 => x0.kind,
      XJ: (x0,x1) => x0.sqlite3_reset(x1),
      XK: (x0,x1,x2,x3) => x0.dart_sqlite3_register_vfs(x1,x2,x3),
      XL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      XM: (x0,x1,x2) => x0.createObjectStore(x1,x2),
      XN: x0 => x0.status,
      XO: x0 => x0.rasterEndMilliseconds,
      XP: x0 => x0.extraAssets,
      Y: x0 => new Array(x0),
      YB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float64Array) return 1;
        return 2;
      },
      YC: (x0,x1) => { x0.lastIndex = x1 },
      YD: () => new TextDecoder("utf-8", {fatal: false}),
      YE: x0 => x0.timeStamp,
      YF: x0 => x0.parentElement,
      YG: x0 => x0.buffer,
      YH: (x0,x1) => { x0.placeholder = x1 },
      YI: x0 => x0.data,
      YJ: x0 => x0.buffer,
      YK: (x0,x1,x2) => globalThis.Atomics.wait(x0,x1,x2),
      YL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      YM: x0 => ({unique: x0}),
      YN: x0 => x0.getReader(),
      YO: x0 => x0.rasterStartMilliseconds,
      YP: x0 => x0.fontManifest,
      Z: o => [o],
      ZB: Function.prototype.call.bind(DataView.prototype.setFloat64),
      ZC: (s, m) => {
        try {
          return new RegExp(s, m);
        } catch (e) {
          return String(e);
        }
      },
      ZD: (a, i, v) => a[i] = v,
      ZE: (x0,x1) => x0.hasAttribute(x1),
      ZF: x0 => x0.innerHeight,
      ZG: x0 => x0.wasmMemory,
      ZH: (x0,x1) => { x0.autocomplete = x1 },
      ZI: x0 => x0.close(),
      ZJ: (x0,x1) => x0.sqlite3_errstr(x1),
      ZK: (x0,x1) => globalThis.Atomics.load(x0,x1),
      ZL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      ZM: (x0,x1,x2,x3) => x0.createIndex(x1,x2,x3),
      ZN: x0 => x0.read(),
      ZO: x0 => x0.imageBitmaps,
      ZP: x0 => x0.assetManifest,
      a: (o0, o1) => [o0, o1],
      aB: (t, s) => t.set(s),
      aC: o => o instanceof RegExp,
      aD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI8ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      aE: x0 => x0.type,
      aF: x0 => x0.innerWidth,
      aG: () => globalThis.window._flutter_skwasmInstance,
      aH: (x0,x1) => { x0.type = x1 },
      aI: (x0,x1) => x0.postMessage(x1),
      aJ: (x0,x1) => x0.sqlite3_errmsg(x1),
      aK: (x0,x1,x2) => globalThis.Atomics.notify(x0,x1,x2),
      aL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      aM: (x0,x1) => x0.createObjectStore(x1),
      aN: x0 => x0.value,
      aO: x0 => x0.canvasKitMaximumSurfaces,
      aP: x0 => x0.buildConfig,
      b: (o0, o1, o2) => [o0, o1, o2],
      bB: Function.prototype.call.bind(DataView.prototype.setFloat32),
      bC: (string, times) => string.repeat(times),
      bD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI16ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      bE: (x0,x1) => x0.getModifierState(x1),
      bF: x0 => x0.height,
      bG: () => new TextDecoder(),
      bH: (x0,x1) => { x0.name = x1 },
      bI: (x0,x1) => ({kind: x0,table: x1}),
      bJ: (x0,x1) => x0.sqlite3_error_offset(x1),
      bK: (x0,x1,x2) => globalThis.Atomics.store(x0,x1,x2),
      bL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      bM: x0 => x0.oldVersion,
      bN: x0 => x0.done,
      bO: x0 => x0.hostElement,
      bP: x0 => x0.length,
      c: (o0, o1, o2, o3) => [o0, o1, o2, o3],
      cB: Function.prototype.call.bind(DataView.prototype.getFloat32),
      cC: x0 => x0.dotAll,
      cD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      cE: x0 => x0.buttons,
      cF: x0 => x0.width,
      cG: (map, o, v) => map.set(o, v),
      cH: (x0,x1) => { x0.placeholder = x1 },
      cI: () => new AbortController(),
      cJ: (x0,x1) => x0.sqlite3_extended_errcode(x1),
      cK: (x0,x1,x2) => x0.setInt32(x1,x2),
      cL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      cM: () => globalThis.indexedDB,
      cN: x0 => x0.cancel(),
      cO: x0 => x0.location,
      cP: x0 => x0.getReader(),
      d: (x0,x1,x2) => { x0[x1] = x2 },
      dB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float32Array) return 1;
        return 2;
      },
      dC: x0 => x0.unicode,
      dD: (s) => +s,
      dE: x0 => x0.ctrlKey,
      dF: x0 => x0.clientHeight,
      dG: (map, o) => map.get(o),
      dH: (x0,x1) => { x0.scrollTop = x1 },
      dI: () => ({}),
      dJ: (x0,x1) => x0.sqlite3_step(x1),
      dK: (x0,x1,x2) => x0.setBigInt64(x1,x2),
      dL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      dM: (x0,x1) => ({name: x0,length: x1}),
      dN: x0 => x0.body,
      dO: (x0,x1) => x0.getModifierState(x1),
      dP: x0 => x0.value,
      e: o => o,
      eB: Function.prototype.call.bind(DataView.prototype.getUint32),
      eC: x0 => x0.ignoreCase,
      eD: s => {
        if (!/^\s*[+-]?(?:Infinity|NaN|(?:\.\d+|\d+(?:\.\d*)?)(?:[eE][+-]?\d+)?)\s*$/.test(s)) {
          return NaN;
        }
        return parseFloat(s);
      },
      eE: x0 => x0.getBoundingClientRect(),
      eF: x0 => x0.clientWidth,
      eG: () => new WeakMap(),
      eH: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      eI: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      eJ: (x0,x1,x2,x3,x4) => x0.dart_sqlite3_bind_blob(x1,x2,x3,x4),
      eK: x0 => new Worker(x0),
      eL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      eM: (x0,x1) => x0.update(x1),
      eN: x0 => x0.headers,
      eO: x0 => x0.metaKey,
      eP: x0 => x0.done,
      f: (o, p) => o[p],
      fB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint32Array) return 1;
        return 2;
      },
      fC: x0 => x0.multiline,
      fD: s => s.trim(),
      fE: x0 => x0.y,
      fF: x0 => x0.isConnected,
      fG: (d, digits) => d.toFixed(digits),
      fH: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      fI: (x0,x1,x2,x3) => x0.request(x1,x2,x3),
      fJ: (x0,x1) => x0.dart_sqlite3_malloc(x1),
      fK: (x0,x1,x2) => new DataView(x0,x1,x2),
      fL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      fM: x0 => x0.name,
      fN: x0 => x0.signal,
      fO: x0 => x0.altKey,
      fP: x0 => x0.read(),
      g: () => globalThis,
      gB: Function.prototype.call.bind(DataView.prototype.getInt32),
      gC: (string, token) => string.split(token),
      gD: x0 => x0.classList,
      gE: x0 => x0.x,
      gF: x0 => x0.head,
      gG: x0 => x0.maxHeight,
      gH: s => {
        if (/[[\]{}()*+?.\\^$|]/.test(s)) {
            s = s.replace(/[[\]{}()*+?.\\^$|]/g, '\\$&');
        }
        return s;
      },
      gI: x0 => x0.name,
      gJ: (x0,x1,x2,x3,x4) => x0.dart_sqlite3_bind_text(x1,x2,x3,x4),
      gK: () => globalThis.Uint8Array,
      gL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      gM: x0 => globalThis.IDBKeyRange.only(x0),
      gN: (x0,x1) => x0.getItem(x1),
      gO: x0 => x0.ctrlKey,
      gP: x0 => x0.body,
      h: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      hB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int32Array) return 1;
        return 2;
      },
      hC: o => o instanceof Array,
      hD: x0 => x0.relatedTarget,
      hE: x0 => x0.top,
      hF: (x0,x1) => { x0.content = x1 },
      hG: x0 => x0.maxWidth,
      hH: x0 => x0.keyCode,
      hI: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      hJ: (x0,x1,x2,x3) => x0.sqlite3_bind_double(x1,x2,x3),
      hK: x0 => x0.communicationBuffer,
      hL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      hM: (x0,x1,x2) => x0.put(x1,x2),
      hN: (x0,x1) => x0.removeItem(x1),
      hO: x0 => x0.isComposing,
      hP: (x0,x1) => new OffscreenCanvas(x0,x1),
      i: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      iB: o => o instanceof Uint16Array,
      iC: (a, i) => a[i],
      iD: x0 => x0.hasFocus(),
      iE: x0 => x0.left,
      iF: (x0,x1) => { x0.name = x1 },
      iG: x0 => x0.minHeight,
      iH: (x0,x1) => x0.scrollIntoView(x1),
      iI: (o, p, v) => o[p] = v,
      iJ: (x0,x1,x2,x3) => x0.sqlite3_bind_int64(x1,x2,x3),
      iK: () => globalThis.Int32Array,
      iL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      iM: (x0,x1) => x0.getKey(x1),
      iN: x0 => x0.sessionStorage,
      iO: x0 => x0.code,
      iP: x0 => x0.assetBase,
      j: (x0,x1) => ({addView: x0,removeView: x1}),
      jB: Function.prototype.call.bind(DataView.prototype.getUint16),
      jC: a => a.length,
      jD: x0 => x0.shiftKey,
      jE: x0 => x0.scrollTop,
      jF: (x0,x1) => x0.removeChild(x1),
      jG: x0 => x0.minWidth,
      jH: x0 => x0.multiViewEnabled,
      jI: (o,s,v) => o[s] = v,
      jJ: x0 => globalThis.BigInt(x0),
      jK: x0 => x0.byteLength,
      jL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      jM: (x0,x1) => x0.delete(x1),
      jN: x0 => x0.localStorage,
      jO: x0 => x0.repeat,
      jP: x0 => x0.loader,
      k: (l, r) => l === r,
      kB: o => o instanceof Int16Array,
      kC: (x0,x1) => x0.test(x1),
      kD: x0 => x0.body,
      kE: x0 => x0.offsetTop,
      kF: x0 => x0.firstChild,
      kG: x0 => x0.debugSkipFontRetryDelay,
      kH: (x0,x1) => x0.replaceWith(x1),
      kI: () => Symbol("jsBoxedDartObjectProperty"),
      kJ: (o, a) => o + a,
      kK: x0 => x0.synchronizationBuffer,
      kL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      kM: (x0,x1) => x0.put(x1),
      kN: (x0,x1,x2) => x0.setItem(x1,x2),
      kO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      kP: () => globalThis._flutter,
      l: x0 => x0.random(),
      lB: Function.prototype.call.bind(DataView.prototype.getInt16),
      lC: x0 => x0.userAgent,
      lD: x0 => x0.visibilityState,
      lE: x0 => x0.scrollLeft,
      lF: x0 => x0.viewConstraints,
      lG: x0 => x0.status,
      lH: (x0,x1) => { x0.className = x1 },
      lI: (x0,x1) => x0.call(x1),
      lJ: (o, a) => o * a,
      lK: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      lL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      lM: (x0,x1,x2) => x0.postMessage(x1,x2),
      lN: (x0,x1) => { x0.href = x1 },
      lO: x0 => globalThis.Intl.supportedValuesOf(x0),
      m: o => o,
      mB: o => o instanceof Uint8ClampedArray,
      mC: x0 => x0.navigator,
      mD: (x0,x1,x2) => x0.removeEventListener(x1,x2),
      mE: x0 => x0.offsetLeft,
      mF: x0 => x0.hostElement,
      mG: (x0,x1,x2) => x0.set(x1,x2),
      mH: (x0,x1) => { x0.tabIndex = x1 },
      mI: x0 => x0.abort(),
      mJ: (x0,x1,x2) => x0.sqlite3_bind_null(x1,x2),
      mK: (x0,x1,x2) => x0.postMessage(x1,x2),
      mL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      mM: x0 => x0.randomUUID(),
      mN: x0 => x0.baseURI,
      mO: () => globalThis.Intl.DateTimeFormat(),
      n: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'number') return 1;
        return 2;
      },
      nB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint8Array) return 1;
        return 2;
      },
      nC: Function.prototype.call.bind(String.prototype.toLowerCase),
      nD: x0 => x0.disconnect(),
      nE: x0 => x0.offsetParent,
      nF: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nG: x0 => x0.arrayBuffer(),
      nH: (x0,x1) => { x0.action = x1 },
      nI: x0 => x0.locks,
      nJ: (x0,x1) => x0.sqlite3_bind_parameter_count(x1),
      nK: x0 => new SharedArrayBuffer(x0),
      nL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nM: () => globalThis.crypto,
      nN: () => globalThis.document,
      nO: x0 => x0.resolvedOptions(),
      o: () => globalThis.Math,
      oB: Function.prototype.call.bind(DataView.prototype.setInt32),
      oC: Object.is,
      oD: x0 => new Intl.Locale(x0),
      oE: x0 => x0.offsetY,
      oF: x0 => ({runApp: x0}),
      oG: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof ArrayBuffer) return 1;
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
          return 2;
        }
        return 3;
      },
      oH: (x0,x1) => { x0.method = x1 },
      oI: () => globalThis.navigator,
      oJ: (x0,x1) => x0.sqlite3_stmt_isexplain(x1),
      oK: (x0,x1,x2,x3) => ({clientVersion: x0,root: x1,synchronizationBuffer: x2,communicationBuffer: x3}),
      oL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      oM: x0 => x0.port2,
      oN: x0 => x0.location,
      oO: x0 => x0.timeZone,
      p: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      pB: Function.prototype.call.bind(DataView.prototype.setUint32),
      pC: x0 => x0.vendor,
      pD: x0 => x0.region,
      pE: x0 => x0.offsetX,
      pF: x0 => x0.persist(),
      pG: (x0,x1) => x0.fetch(x1),
      pH: (x0,x1) => { x0.noValidate = x1 },
      pI: () => {
        return typeof process != "undefined" &&
               Object.prototype.toString.call(process) == "[object process]" &&
               process.platform == "win32"
      },
      pJ: (x0,x1) => x0.dart_sqlite3_free(x1),
      pK: x0 => x0.close(),
      pL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      pM: x0 => x0.terminate(),
      pN: (x0,x1) => x0.register(x1),
      pO: (x0,x1) => x0.querySelector(x1),
      q: b => !!b,
      qB: Function.prototype.call.bind(DataView.prototype.setInt16),
      qC: (x0,x1) => x0.createTextNode(x1),
      qD: x0 => x0.script,
      qE: (o, p, r) => o.replace(p, () => r),
      qF: x0 => x0.storage,
      qG: x0 => x0.fontFallbackBaseUrl,
      qH: x0 => x0.click(),
      qI: () => {
        // On browsers return `globalThis.location.href`
        if (globalThis.location != null) {
          return globalThis.location.href;
        }
        return null;
      },
      qJ: (x0,x1,x2,x3,x4,x5,x6) => x0.sqlite3_prepare_v3(x1,x2,x3,x4,x5,x6),
      qK: x0 => x0.getSize(),
      qL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      qM: (x0,x1) => new SharedWorker(x0,x1),
      qN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      qO: (x0,x1) => x0.createElement(x1),
      r: () => globalThis.document,
      rB: Function.prototype.call.bind(DataView.prototype.setUint16),
      rC: (x0,x1) => { x0.id = x1 },
      rD: x0 => x0.language,
      rE: (o, p, r) => o.replaceAll(p, () => r),
      rF: x0 => x0.navigator,
      rG: (handle) => clearInterval(handle),
      rH: (x0,x1) => x0.getElementsByClassName(x1),
      rI: (o, p) => p in o,
      rJ: (x0,x1,x2,x3,x4,x5) => x0.sqlite3_exec(x1,x2,x3,x4,x5),
      rK: (x0,x1) => x0.truncate(x1),
      rL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      rM: x0 => x0.start(),
      rN: x0 => x0.state,
      rO: (x0,x1) => x0.appendChild(x1),
      s: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      sB: Function.prototype.call.bind(DataView.prototype.setUint8),
      sC: (x0,x1) => { x0.nonce = x1 },
      sD: x0 => x0.languages,
      sE: x0 => x0.deltaMode,
      sF: () => globalThis.window,
      sG: (ms, c) =>
      setInterval(() => dartInstance.exports.$invokeCallback(c), ms),
      sH: (x0,x1) => x0.dispatchEvent(x1),
      sI: x0 => x0.groups,
      sJ: (x0,x1) => x0.sqlite3_close_v2(x1),
      sK: x0 => ({at: x0}),
      sL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      sM: x0 => x0.port,
      sN: x0 => x0.active,
      sO: x0 => x0.body,
      t: (x0,x1) => x0.focus(x1),
      tB: Function.prototype.call.bind(DataView.prototype.setInt8),
      tC: x0 => x0.nonce,
      tD: (x0,x1) => x0.observe(x1),
      tE: x0 => x0.deltaY,
      tF: Function.prototype.call.bind(DataView.prototype.getBigInt64),
      tG: () => Date.now(),
      tH: (x0,x1) => x0.createEvent(x1),
      tI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      tJ: (x0,x1) => x0.sqlite3_changes(x1),
      tK: x0 => x0.flush(),
      tL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      tM: (x0,x1) => x0.sqlite3_last_insert_rowid(x1),
      tN: x0 => x0.waiting,
      tO: (x0,x1) => { x0.id = x1 },
      u: () => ({}),
      uB: Function.prototype.call.bind(DataView.prototype.getInt8),
      uC: () => globalThis.window.flutterConfiguration,
      uD: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      uE: x0 => x0.deltaX,
      uF: Function.prototype.call.bind(DataView.prototype.setBigInt64),
      uG: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      uH: (x0,x1,x2,x3) => x0.initEvent(x1,x2,x3),
      uI: (x0,x1) => x0.postMessage(x1),
      uJ: (x0,x1,x2) => x0.sqlite3_column_name(x1,x2),
      uK: (x0,x1) => x0.write(x1),
      uL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      uM: (x0,x1) => x0.matchMedia(x1),
      uN: x0 => x0.installing,
      uO: (x0,x1,x2) => x0.addEventListener(x1,x2),
      v: (o, p, v) => o[p] = v,
      vB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int8Array) return 1;
        return 2;
      },
      vC: (x0,x1) => x0.attachShadow(x1),
      vD: x0 => new ResizeObserver(x0),
      vE: x0 => x0.wheelDeltaY,
      vF: (o, start, length) => new BigInt64Array(o.buffer, o.byteOffset + start, length),
      vG: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF64ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      vH: x0 => x0.readText(),
      vI: x0 => x0.close(),
      vJ: (x0,x1,x2) => x0.sqlite3_column_blob(x1,x2),
      vK: (x0,x1,x2) => x0.write(x1,x2),
      vL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      vM: x0 => x0.matches,
      vN: (x0,x1) => { x0.onmessage = x1 },
      vO: x0 => x0.click(),
      w: () => [],
      wB: (o, start, length) => new Float64Array(o.buffer, o.byteOffset + start, length),
      wC: (x0,x1) => x0.createElement(x1),
      wD: (x0,x1) => x0.getPropertyValue(x1),
      wE: x0 => x0.wheelDeltaX,
      wF: o => o.byteLength,
      wG: (x0,x1,x2,x3) => x0.pushState(x1,x2,x3),
      wH: x0 => x0.clipboard,
      wI: (x0,x1) => ({i: x0,p: x1}),
      wJ: (x0,x1,x2) => x0.sqlite3_column_bytes(x1,x2),
      wK: x0 => x0.createSyncAccessHandle(),
      wL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      wM: x0 => x0.maxTouchPoints,
      wN: x0 => x0.payload,
      wO: (x0,x1) => x0.removeChild(x1),
      x: (a, i) => a.push(i),
      xB: (o, start, length) => new Float32Array(o.buffer, o.byteOffset + start, length),
      xC: x0 => x0.scale,
      xD: x0 => globalThis.parseFloat(x0),
      xE: x0 => x0.bottom,
      xF: () => typeof dartUseDateNowForTicks !== "undefined",
      xG: x0 => x0.history,
      xH: (x0,x1) => x0.writeText(x1),
      xI: () => new Array(),
      xJ: (x0,x1,x2) => x0.sqlite3_column_text(x1,x2),
      xK: x0 => ({create: x0}),
      xL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      xM: x0 => x0.userAgent,
      xN: x0 => x0.reply,
      xO: x0 => x0.firstChild,
      y: x0 => new Int8Array(x0),
      yB: (o, start, length) => new Uint32Array(o.buffer, o.byteOffset + start, length),
      yC: x0 => x0.visualViewport,
      yD: (x0,x1) => x0.getComputedStyle(x1),
      yE: x0 => x0.right,
      yF: () => Date.now(),
      yG: x0 => x0.search,
      yH: x0 => x0.unlock(),
      yI: (x0,x1) => ({c: x0,r: x1}),
      yJ: (x0,x1,x2) => x0.sqlite3_column_double(x1,x2),
      yK: (x0,x1,x2) => x0.getFileHandle(x1,x2),
      yL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      yM: x0 => ({type: x0}),
      yN: x0 => x0.id,
      yO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      z: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI8ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      zB: (o, start, length) => new Int32Array(o.buffer, o.byteOffset + start, length),
      zC: x0 => x0.devicePixelRatio,
      zD: x0 => x0.documentElement,
      zE: x0 => x0.clientY,
      zF: () => 1000 * performance.now(),
      zG: x0 => x0.location,
      zH: (x0,x1) => x0.lock(x1),
      zI: (x0,x1) => { x0.onmessage = x1 },
      zJ: x0 => globalThis.Number(x0),
      zK: x0 => ({create: x0}),
      zL: (x0,x1) => x0.getBigInt64(x1),
      zM: (x0,x1,x2) => new File(x0,x1,x2),
      zN: x0 => x0.action,
      zO: x0 => x0.parentNode,

    };

    const baseImports = {
      _: dart2wasm,
      Math: Math,
      Date: Date,
      Object: Object,
      Array: Array,
      Reflect: Reflect,
      WebAssembly: {
        JSTag: WebAssembly.JSTag,
      },
      "": new Proxy({}, { get(_, prop) { return prop; } }),

    };

    

    dartInstance = await WebAssembly.instantiate(this.module, {
      ...baseImports,
      ...additionalImports,
      
    });

    return new InstantiatedApp(this, dartInstance);
  }
}

class InstantiatedApp {
  constructor(compiledApp, instantiatedModule) {
    this.compiledApp = compiledApp;
    this.instantiatedModule = instantiatedModule;
  }

  // Call the main function with the given arguments.
  invokeMain(...args) {
    this.instantiatedModule.exports.$invokeMain(args);
  }
}
