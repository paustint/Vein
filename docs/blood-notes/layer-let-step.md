# State in a layer

A layer's `let` step takes one direct call without type arguments, so `std.sync.Shared.new_mutex<T>(…)` there is refused (`layer_step`).
Put it in a helper function and call that.
