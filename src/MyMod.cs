using ShapezShifter.SharpDetour;
using UnityEngine;
using JetBrains.Annotations;

[UsedImplicitly]
public class MyMod : IMod
{
    public MyMod()
    {
        Debug.Log("[MyMod] Hello from MyMod!");
    }

    public void Dispose()
    {
        Debug.Log("[MyMod] Disposed");
    }
}
