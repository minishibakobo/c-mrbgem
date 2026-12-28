use std::ffi::{c_char, CStr};

#[no_mangle]
pub extern "C" fn words_count(text: *const c_char) -> i32 {
    let text = unsafe { CStr::from_ptr(text) }.to_string_lossy();
    text.split_whitespace().map(String::from).collect::<Vec<_>>().len() as i32
}

#[no_mangle]
pub extern "C" fn words_checked_double(number: i32) -> i32 {
    std::panic::set_hook(Box::new(|_| {}));
    std::panic::catch_unwind(|| number.checked_mul(2).unwrap()).unwrap_or(-1)
}
