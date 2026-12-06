using Agente;

namespace Agente.Tests;

public class VersaoTests
{
    [Fact]
    public void Atual_E_0_1_0()
    {
        Assert.Equal("0.1.0", Versao.Atual);
    }
}
