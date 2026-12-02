// CYBERSAND_BVH_JOIN_BEGIN
#[cfg(feature = "parallel")]
fn receive_deferred_bvh<T>(rx: std::sync::mpsc::Receiver<T>) -> T {
    use std::sync::mpsc::TryRecvError;
    loop {
        match rx.try_recv() {
            Ok(task) => return task,
            Err(TryRecvError::Disconnected) => panic!("the deferred BVH optimization task died"),
            Err(TryRecvError::Empty) => match rayon::yield_now() {
                Some(rayon::Yield::Executed) => {},
                Some(rayon::Yield::Idle) => std::thread::yield_now(),
                None => return rx.recv().expect("the deferred BVH optimization task died"),
            },
        }
    }
}
// CYBERSAND_BVH_JOIN_END
