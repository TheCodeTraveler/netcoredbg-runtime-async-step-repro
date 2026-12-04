Console.WriteLine("start");
var r = await Chain.Outer();
Console.WriteLine($"result {r}");

static class Chain
{
	public static async Task<int> Outer()
	{
		int a = 1;
		var b = await Middle(a);
		return b + 100;
	}

	static async Task<int> Middle(int x)
	{
		int y = x + 1;
		var z = await Inner(y);
		return z + 10;
	}

	static async Task<int> Inner(int p)
	{
		int q = p * 2;
		await Task.Yield();
		int w = q + 3;
		return w;
	}
}
