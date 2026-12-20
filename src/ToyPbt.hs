-- | A minimal property-based testing library. It comes with a random generator of `Word64` values
-- and the test runner only.
--
-- - It doesn't shrink.
--
-- ==== __Examples__
--
-- >>> checkWith 0 100 "reverse . reverse == id" (list (int 0 9)) (\xs -> reverse (reverse xs) == xs)
-- +++ reverse . reverse == id: OK, passed 100 tests.
-- True
--
-- >>> checkWith 0 100 "reverse == id" (list (int 0 9)) (\xs -> reverse xs == xs)
-- --- reverse == id: Falsified after 1 tests (seed 0):
--     [4,8,3,8,3]
-- False
module ToyPbt
  ( Seed,
    Gen,
    check,
    checkWith,
    runGen,
    chooseUpTo,
    bool,
    int,
    element,
    list,
  )
where

import Data.Bits ((.>>.), (.^.))
import Data.List (unfoldr)
import Data.Word (Word64)
import GHC.Clock (getMonotonicTimeNSec)
import GHC.Stack (HasCallStack)

-- | Wraps the seed value.
newtype Gen a = Gen {unGen :: Seed -> (a, Seed)}

-- | The seed for random value generation.
type Seed = Word64

-- | Runs 100 random tests with a fresh seed. Returns whether the property held.
check :: (Show a) => String -> Gen a -> (a -> Bool) -> IO Bool
check name g p = do
  seed <- getMonotonicTimeNSec
  checkWith seed 100 name g p

-- | Runs @n@ random tests from @seed@; the same seed reproduces the same run.
checkWith :: (Show a) => Seed -> Int -> String -> Gen a -> (a -> Bool) -> IO Bool
checkWith seed n name g p =
  case failures of
    [] -> do
      putStrLn $ concat ["+++ ", name, ": OK, passed ", show n, " tests."]
      pure True
    (i, a) : _ -> do
      putStrLn $ concat ["--- ", name, ": Falsified after ", show i, " tests (seed ", show seed, "):"]
      putStrLn $ "    " ++ show a
      pure False
  where
    seeds = unfoldr (Just . splitMix) seed
    failures =
      [ (i, a)
      | (i, s) <- zip [1 :: Int ..] (take n seeds),
        let a = runGen g s,
        not (p a)
      ]

-- | Runs a generator from a seed.
--
-- ==== __Examples__
--
-- >>> runGen (list (int 0 9)) 0
-- [0,4,0,0,0,6,1,7,2]
runGen :: Gen a -> Seed -> a
runGen (Gen g) seed = fst (g seed)

-- | A number in @[0, n]@.
chooseUpTo :: Word64 -> Gen Word64
chooseUpTo n = Gen $ \s ->
  let (x, s1) = splitMix s
      v = if n == maxBound then x else x `mod` (n + 1)
   in (v, s1)

-- | 'True' or 'False' with equal probability.
bool :: Gen Bool
bool = (== 1) <$> chooseUpTo 1

-- | An integer in @[lo, hi]@, uniformly. Errors if @lo > hi@.
int :: (HasCallStack) => Int -> Int -> Gen Int
int lo hi
  | lo > hi = error "ToyPbt.int: empty range"
  | otherwise = do
      d <- chooseUpTo (fromIntegral hi - fromIntegral lo)
      pure (lo + fromIntegral d)

-- | One of the given values, uniformly. Errors on an empty list.
element :: (HasCallStack) => [a] -> Gen a
element [] = error "ToyPbt.element: empty list"
element xs = do
  i <- chooseUpTo (fromIntegral (length xs - 1))
  pure (xs !! fromIntegral i)

-- | A list of values from the given generator. Stops with probability 1/4 before
-- each element: mean length 3.
list :: Gen a -> Gen [a]
list g = do
  continue <- chooseUpTo 3
  case continue of
    0 -> pure []
    _ -> (:) <$> g <*> list g

instance Functor Gen where
  fmap f (Gen g) = Gen $ \s ->
    let (a, s1) = g s
     in (f a, s1)

instance Applicative Gen where
  pure a = Gen $ \s -> (a, s)
  Gen gf <*> Gen ga = Gen $ \s ->
    let (f, s1) = gf s
        (a, s2) = ga s1
     in (f a, s2)

instance Monad Gen where
  Gen g >>= k = Gen $ \s ->
    let (a, s1) = g s
     in unGen (k a) s1

-- | SplitMix64: (output, next state).
splitMix :: Seed -> (Word64, Seed)
splitMix s =
  let s1 = s + 0x9e3779b97f4a7c15
      z1 = (s1 .^. (s1 .>>. 30)) * 0xbf58476d1ce4e5b9
      z2 = (z1 .^. (z1 .>>. 27)) * 0x94d049bb133111eb
   in (z2 .^. (z2 .>>. 31), s1)
