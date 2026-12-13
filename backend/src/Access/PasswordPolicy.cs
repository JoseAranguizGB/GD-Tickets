// Comparte los requisitos de contraseña del administrador y los operadores.
internal static class PasswordPolicy
{
    public static bool IsValid(string? password) =>
        password is { Length: >= 6 and <= 128 }
        && password.Any(char.IsUpper)
        && password.Any(char.IsLower)
        && password.Any(char.IsDigit)
        && password.Any(value => char.IsPunctuation(value) || char.IsSymbol(value));
}
